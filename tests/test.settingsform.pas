unit test.settingsform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, FileUtil, fpcunit, testregistry,
  tyControls.Controller, tyControls.BuiltinThemes, tyControls.Form, tyControls.TyLabel,
  tyControls.Button, tyControls.SpinEdit, tyControls.Edit, tyControls.ComboBox,
  tyControls.CheckBox, tyControls.TabStrip, tyControls.TabSheet, tyControls.PageControl,
  tyreader.paths, tyreader.jsonfile, tyreader.settings, tyreader.strings, tyreader.mainform,
  tyreader.settingsform, test.view, test.support;

type
  TSettingsFormTest = class(TTestCase)
  private
    F: TSettingsForm;
    FEvents: Integer;
    FLast: TReaderSettings;
    procedure SettingsChanged(Sender: TObject; const ASettings: TReaderSettings);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ShowsWhatItWasGiven;
    procedure EveryThemeIsListed;
    procedure ChangeFiresWithTheNewValues;
    procedure EveryControlFires;
    procedure DefaultsButtonResets;
    procedure CurrentRoundTrips;
    procedure FieldsWithoutAControlSurvive;
    procedure UnknownThemeIsKept;
    procedure DefaultFontHasAName;
    procedure DefaultFontButtonClearsTheFont;
    procedure MainFormAppliesTheDialog;
    procedure WritesDialogSample;
  end;

implementation

type
  { Reaches the main form's protected dialog factory, the part of actSettings before ShowModal. }
  TMainFormAccess = class(TMainForm);

procedure TSettingsFormTest.SettingsChanged(Sender: TObject; const ASettings: TReaderSettings);
begin
  Inc(FEvents);
  FLast := ASettings;
end;

procedure TSettingsFormTest.SetUp;
begin
  FEvents := 0;
  FLast := Default(TReaderSettings);
  F := TSettingsForm.Create(nil);
  F.OnSettingsChanged := @SettingsChanged;
end;

procedure TSettingsFormTest.TearDown;
begin
  FreeAndNil(F);
  // MainFormAppliesTheDialog lets a main form drive the global controller
  TyDefaultController.Mode := 'light';
end;

procedure TSettingsFormTest.ShowsWhatItWasGiven;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;  S.FontSize := 20;  S.ThemeMode := 'dark';  S.ScrollBarMode := 'hidden';
  F.LoadFrom(S);
  AssertEquals(20, F.FontSizeEdit.Value);
  AssertEquals(1, F.ModeCombo.ItemIndex);
  AssertFalse(F.ScrollBarCheck.Checked);
  AssertEquals(0, FEvents);                         // loading fires nothing
  AssertEquals(150, F.LineSpacingEdit.Value);
  AssertEquals(32, F.MarginLeftEdit.Value);
  AssertEquals(24, F.MarginBottomEdit.Value);
  AssertEquals(3, F.WheelLinesEdit.Value);
  AssertTrue(F.RestoreCheck.Checked);
  AssertEquals('default', F.ThemeCombo.Text);
end;

procedure TSettingsFormTest.EveryThemeIsListed;
var
  Names: TStringArray;
  I: Integer;
begin
  Names := TyBuiltinThemeNames;
  AssertEquals(Length(Names), F.ThemeCombo.Items.Count);
  for I := 0 to High(Names) do
    AssertEquals(Names[I], F.ThemeCombo.Items[I]);
end;

procedure TSettingsFormTest.ChangeFiresWithTheNewValues;
begin
  F.LoadFrom(DefaultSettings);
  F.FontSizeEdit.Value := 22;
  AssertEquals('one event', 1, FEvents);
  AssertEquals(22, FLast.FontSize);
  AssertEquals(150, FLast.LineSpacingPct);          // untouched fields survive
end;

{ Every control reports a change set from code, each once; none needs its handler called. }
procedure TSettingsFormTest.EveryControlFires;

  procedure Expect(const AWhat: string; ACount: Integer);
  begin
    AssertEquals(AWhat + ' fires once', ACount, FEvents);
  end;

begin
  F.LoadFrom(DefaultSettings);
  F.LineSpacingEdit.Value := 200;   Expect('line spacing', 1);
  F.ParaSpacingEdit.Value := 12;    Expect('paragraph spacing', 2);
  F.IndentEdit.Value := 0;          Expect('indent', 3);
  F.MarginLeftEdit.Value := 40;     Expect('left margin', 4);
  F.MarginRightEdit.Value := 41;    Expect('right margin', 5);
  F.MarginTopEdit.Value := 42;      Expect('top margin', 6);
  F.MarginBottomEdit.Value := 43;   Expect('bottom margin', 7);
  F.ScrollBarCheck.Checked := False;  Expect('scroll bar', 8);
  F.ThemeCombo.ItemIndex := 2;      Expect('theme', 9);
  F.ModeCombo.ItemIndex := 1;       Expect('mode', 10);
  F.WheelLinesEdit.Value := 7;      Expect('wheel lines', 11);
  F.RestoreCheck.Checked := False;  Expect('restore', 12);
  AssertEquals(200, FLast.LineSpacingPct);
  AssertEquals(12, FLast.ParaSpacing);
  AssertEquals(0, FLast.IndentChars);
  AssertEquals(40, FLast.MarginLeft);
  AssertEquals(41, FLast.MarginRight);
  AssertEquals(42, FLast.MarginTop);
  AssertEquals(43, FLast.MarginBottom);
  AssertEquals('hidden', FLast.ScrollBarMode);
  AssertEquals(TyBuiltinThemeNames[2], FLast.ThemeName);
  AssertEquals('dark', FLast.ThemeMode);
  AssertEquals(7, FLast.WheelLines);
  AssertFalse(FLast.RestoreLastBook);
end;

procedure TSettingsFormTest.DefaultsButtonResets;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;  S.FontSize := 30;  S.WindowWidth := 1234;
  S.ThemeMode := 'dark';  S.FontName := '宋体';  S.LetterSpacing := 3;
  F.LoadFrom(S);
  F.DefaultsButton.Click;
  AssertEquals('one event', 1, FEvents);
  AssertEquals(14, FLast.FontSize);
  AssertEquals(1234, FLast.WindowWidth);            // window geometry is not a preference to reset
  AssertEquals('light', FLast.ThemeMode);
  AssertEquals('', FLast.FontName);
  AssertEquals('a field without a control is kept', 3, FLast.LetterSpacing);
  AssertEquals('the controls show it', 14, F.FontSizeEdit.Value);
  AssertEquals(0, F.ModeCombo.ItemIndex);
  AssertEquals(rsDefaultFont, F.FontButton.Caption);
end;

procedure TSettingsFormTest.CurrentRoundTrips;
var
  S, T: TReaderSettings;
begin
  S := DefaultSettings;  S.MarginLeft := 77;  S.IndentChars := 0;  S.FontName := '宋体';
  F.LoadFrom(S);
  T := F.Current;
  AssertEquals(77, T.MarginLeft);  AssertEquals(0, T.IndentChars);  AssertEquals('宋体', T.FontName);
  AssertEquals('宋体', F.FontButton.Caption);
end;

procedure TSettingsFormTest.FieldsWithoutAControlSurvive;
var
  S, T: TReaderSettings;
begin
  S := DefaultSettings;
  S.LetterSpacing := 4;
  S.WindowLeft := 11;  S.WindowTop := 22;  S.WindowWidth := 800;  S.WindowHeight := 600;
  S.WindowMaximized := True;
  F.LoadFrom(S);
  F.FontSizeEdit.Value := 18;
  T := FLast;
  AssertEquals(4, T.LetterSpacing);
  AssertEquals(11, T.WindowLeft);  AssertEquals(22, T.WindowTop);
  AssertEquals(800, T.WindowWidth);  AssertEquals(600, T.WindowHeight);
  AssertTrue(T.WindowMaximized);
end;

procedure TSettingsFormTest.UnknownThemeIsKept;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.ThemeName := 'no-such-theme';
  F.LoadFrom(S);
  AssertEquals('nothing selected', -1, F.ThemeCombo.ItemIndex);
  AssertEquals('no-such-theme', F.Current.ThemeName);
  F.FontSizeEdit.Value := 16;
  AssertEquals('another change keeps it', 'no-such-theme', FLast.ThemeName);
end;

procedure TSettingsFormTest.DefaultFontHasAName;
begin
  F.LoadFrom(DefaultSettings);
  AssertEquals(rsDefaultFont, F.FontButton.Caption);
  AssertFalse('already the default', F.FontDefaultButton.Enabled);
  AssertEquals('', F.Current.FontName);
end;

procedure TSettingsFormTest.DefaultFontButtonClearsTheFont;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.FontName := '宋体';
  F.LoadFrom(S);
  AssertTrue(F.FontDefaultButton.Enabled);
  F.FontDefaultButton.Click;
  AssertEquals(1, FEvents);
  AssertEquals('', FLast.FontName);
  AssertEquals(rsDefaultFont, F.FontButton.Caption);
  AssertFalse(F.FontDefaultButton.Enabled);
end;

procedure TSettingsFormTest.MainFormAppliesTheDialog;
var
  Dir: string;
  Main: TMainFormAccess;
  Dlg: TSettingsForm;
  Saved: TReaderSettings;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyreader-settingsform-%d-%d', [GetProcessID, GetTickCount64]);
  ForceDirectories(Dir);
  Dir := IncludeTrailingPathDelimiter(Dir);
  OverrideDataDir(Dir);
  Main := nil;
  Dlg := nil;
  try
    Main := TMainFormAccess.Create(nil);
    Dlg := Main.CreateSettingsDialog;
    AssertEquals('loaded from the main form', Main.Settings.FontSize, Dlg.FontSizeEdit.Value);
    Dlg.FontSizeEdit.Value := 23;
    AssertEquals('applied', 23, Main.Settings.FontSize);
    AssertTrue('the file reads', LoadSettings(SettingsFileName, Saved) = jlOk);
    AssertEquals('saved', 23, Saved.FontSize);
  finally
    Dlg.Free;
    Main.Free;
    OverrideDataDir(TestDataRoot);
    DeleteDirectory(Dir, False);
  end;
end;

type
  TLabelAccess = class(TTyLabel);
  TButtonAccess = class(TTyCustomButton);
  TEditAccess = class(TTyCustomEdit);
  TComboAccess = class(TTyCustomComboBox);
  TCheckAccess = class(TTyCustomCheckBox);
  TStripAccess = class(TTyCustomTabStrip);
  TSheetAccess = class(TTyCustomTabSheet);
  TBarAccess = class(TTyCustomTitleBar);

procedure TSettingsFormTest.WritesDialogSample;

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
    else if AControl is TTyCustomTabStrip then
      TStripAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomTabSheet then
      TSheetAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyLabel then
      TLabelAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomEdit then
      TEditAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomComboBox then
      TComboAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomCheckBox then
      TCheckAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomButton then
      TButtonAccess(AControl).RenderTo(ACanvas, R, 96);
    if AControl is TWinControl then
      for I := 0 to TWinControl(AControl).ControlCount - 1 do
        RenderTree(ACanvas, TWinControl(AControl).Controls[I], R.Left, R.Top);
  end;

  { Without a window the align engine leaves the pages unplaced; put the shown one where
    it would lay it, as the library's own headless tests do. }
  procedure ShowPage(AIndex: Integer);
  begin
    F.Pages.ActivePageIndex := AIndex;
    F.Pages.ActivePage.BoundsRect := F.Pages.DisplayRect;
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
  S: TReaderSettings;
  Mode: string;
begin
  S := DefaultSettings;
  S.FontName := 'Microsoft YaHei UI';
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    F.Controller := Ctrl;
    for Mode in ['light', 'dark'] do
    begin
      Ctrl.Mode := Mode;
      S.ThemeMode := Mode;
      F.LoadFrom(S);
      ShowPage(0);
      Save('settings-look-' + Mode + '.png');
      ShowPage(1);
      Save('settings-general-' + Mode + '.png');
    end;
    F.Controller := nil;
  finally
    Ctrl.Free;
  end;
  AssertEquals('the global mode is untouched', 'light', TyDefaultController.Mode);
  AssertTrue(FileExists(LookSampleDir + 'settings-general-dark.png'));
end;

initialization
  RegisterTest(TSettingsFormTest);

end.
