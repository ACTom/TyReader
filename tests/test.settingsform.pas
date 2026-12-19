unit test.settingsform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, FileUtil, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.BuiltinThemes, tyControls.Form,
  tyControls.TyLabel, tyControls.Button, tyControls.SpinEdit, tyControls.Edit,
  tyControls.ComboBox, tyControls.CheckBox, tyControls.TabStrip, tyControls.TabSheet,
  tyControls.PageControl, tyControls.Panel, tyControls.TrackBar, tyControls.ColorButton,
  tyreader.paths, tyreader.jsonfile, tyreader.commands, tyreader.settings, tyreader.strings,
  tyreader.mainform, tyreader.settingsform, test.view, test.support;

type
  TSettingsFormTest = class(TTestCase)
  private
    F: TSettingsForm;
    FEvents: Integer;
    FSaves: Integer;
    FLast: TReaderSettings;
    procedure SettingsChanged(Sender: TObject; const ASettings: TReaderSettings);
    procedure SaveAsked(Sender: TObject);
    { Every control set, from code, to a value other than DefaultSettings'. }
    procedure ChangeEveryControl;
    { A new folder under the temp folder, for a main form's data; the caller deletes it. }
    function NewDataDir: string;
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
    procedure FivePages;
    procedure LetterSpacingHasAControl;
    procedure CustomColourControlsOnlyForCustom;
    procedure PreviewShowsTheScheme;
    procedure ChosenPictureIsShown;
    procedure OnlyTheCurrentSpeedControlIsEnabled;
    procedure SpeedLabelFollowsTheTrack;
    procedure EditedFieldListIsComplete;
    procedure SavesAreDebounced;
    procedure ClosingCommitsATypedNumber;
    procedure WritesDialogSample;
  end;

implementation

type
  { Reaches the main form's protected dialog factory, the part of actSettings before ShowModal. }
  TMainFormAccess = class(TMainForm);

const
  { The fields the dialog edits, in TReaderSettings' order; the shortcuts join them when the
    shortcuts page edits them. }
  DialogFields = 'ThemeName ThemeMode FontName FontSize LineSpacingPct ParaSpacing IndentChars ' +
    'LetterSpacing MarginLeft MarginRight MarginTop MarginBottom WheelLines ScrollBarMode ' +
    'ReadingScheme SchemeBackColor SchemeTextColor BackgroundImage BackgroundMode ClickToTurn ' +
    'AutoTurnMode AutoLineSeconds AutoPageSeconds AutoScrollSpeed RestoreLastBook';
  { Every other field. }
  OtherFields = 'Shortcuts WindowLeft WindowTop WindowWidth WindowHeight WindowMaximized ' +
    'SidebarVisible SidebarWidth SidebarTab';
  APicture = 'C:\pictures\paper.png';

function SameKeys(const A, B: TShortcuts): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if A[I] <> B[I] then
        Exit(False);
end;

{ The words of AText, one space apart, in alphabetical order. }
function SortedWords(const AText: string): string;
var
  Words: TStringList;
begin
  Words := TStringList.Create;
  try
    Words.Delimiter := ' ';
    Words.StrictDelimiter := True;
    Words.DelimitedText := AText;
    Words.Sort;
    Result := Words.DelimitedText;
  finally
    Words.Free;
  end;
end;

{ The names of the fields in which A and B differ, in declaration order, one space apart. }
function ChangedFields(const A, B: TReaderSettings): string;
var
  Names: string;
  C: TCommand;
  KeysDiffer: Boolean;

  procedure Check(ADiffers: Boolean; const AName: string);
  begin
    if ADiffers then
      Names := Trim(Names + ' ' + AName);
  end;

begin
  Names := '';
  Check(A.ThemeName <> B.ThemeName, 'ThemeName');
  Check(A.ThemeMode <> B.ThemeMode, 'ThemeMode');
  Check(A.FontName <> B.FontName, 'FontName');
  Check(A.FontSize <> B.FontSize, 'FontSize');
  Check(A.LineSpacingPct <> B.LineSpacingPct, 'LineSpacingPct');
  Check(A.ParaSpacing <> B.ParaSpacing, 'ParaSpacing');
  Check(A.IndentChars <> B.IndentChars, 'IndentChars');
  Check(A.LetterSpacing <> B.LetterSpacing, 'LetterSpacing');
  Check(A.MarginLeft <> B.MarginLeft, 'MarginLeft');
  Check(A.MarginRight <> B.MarginRight, 'MarginRight');
  Check(A.MarginTop <> B.MarginTop, 'MarginTop');
  Check(A.MarginBottom <> B.MarginBottom, 'MarginBottom');
  Check(A.WheelLines <> B.WheelLines, 'WheelLines');
  Check(A.ScrollBarMode <> B.ScrollBarMode, 'ScrollBarMode');
  Check(A.ReadingScheme <> B.ReadingScheme, 'ReadingScheme');
  Check(A.SchemeBackColor <> B.SchemeBackColor, 'SchemeBackColor');
  Check(A.SchemeTextColor <> B.SchemeTextColor, 'SchemeTextColor');
  Check(A.BackgroundImage <> B.BackgroundImage, 'BackgroundImage');
  Check(A.BackgroundMode <> B.BackgroundMode, 'BackgroundMode');
  Check(A.ClickToTurn <> B.ClickToTurn, 'ClickToTurn');
  Check(A.AutoTurnMode <> B.AutoTurnMode, 'AutoTurnMode');
  Check(A.AutoLineSeconds <> B.AutoLineSeconds, 'AutoLineSeconds');
  Check(A.AutoPageSeconds <> B.AutoPageSeconds, 'AutoPageSeconds');
  Check(A.AutoScrollSpeed <> B.AutoScrollSpeed, 'AutoScrollSpeed');
  KeysDiffer := False;
  for C := Low(TCommand) to High(TCommand) do
    if not SameKeys(A.Shortcuts[C], B.Shortcuts[C]) then
      KeysDiffer := True;
  Check(KeysDiffer, 'Shortcuts');
  Check(A.RestoreLastBook <> B.RestoreLastBook, 'RestoreLastBook');
  Check(A.WindowLeft <> B.WindowLeft, 'WindowLeft');
  Check(A.WindowTop <> B.WindowTop, 'WindowTop');
  Check(A.WindowWidth <> B.WindowWidth, 'WindowWidth');
  Check(A.WindowHeight <> B.WindowHeight, 'WindowHeight');
  Check(A.WindowMaximized <> B.WindowMaximized, 'WindowMaximized');
  Check(A.SidebarVisible <> B.SidebarVisible, 'SidebarVisible');
  Check(A.SidebarWidth <> B.SidebarWidth, 'SidebarWidth');
  Check(A.SidebarTab <> B.SidebarTab, 'SidebarTab');
  Result := Names;
end;

procedure TSettingsFormTest.SettingsChanged(Sender: TObject; const ASettings: TReaderSettings);
begin
  Inc(FEvents);
  FLast := ASettings;
end;

procedure TSettingsFormTest.SaveAsked(Sender: TObject);
begin
  Inc(FSaves);
end;

procedure TSettingsFormTest.ChangeEveryControl;
begin
  F.ThemeCombo.ItemIndex := (F.ThemeCombo.ItemIndex + 1) mod F.ThemeCombo.Items.Count;
  F.ModeCombo.ItemIndex := 1;
  F.UseFont('宋体');
  F.FontSizeEdit.Value := 20;
  F.LineSpacingEdit.Value := 200;
  F.ParaSpacingEdit.Value := 12;
  F.IndentEdit.Value := 0;
  F.LetterSpacingEdit.Value := 2;
  F.MarginLeftEdit.Value := 40;
  F.MarginRightEdit.Value := 41;
  F.MarginTopEdit.Value := 42;
  F.MarginBottomEdit.Value := 43;
  F.WheelLinesEdit.Value := 7;
  F.ScrollBarCombo.ItemIndex := 2;
  F.SchemeCombo.ItemIndex := 4;
  F.BackColorButton.SelectedColor := TyRGB($11, $22, $33);
  F.TextColorButton.SelectedColor := TyRGB($44, $55, $66);
  F.UsePicture(APicture);
  F.ImageModeCombo.ItemIndex := 2;
  F.ClickToTurnCheck.Checked := False;
  F.AutoModeCombo.ItemIndex := 0;
  F.AutoLineEdit.Value := 9;
  F.AutoPageEdit.Value := 77;
  F.AutoSpeedTrack.Position := 33;
  F.RestoreCheck.Checked := False;
end;

function TSettingsFormTest.NewDataDir: string;
begin
  Result := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyreader-settingsform-%d-%d', [GetProcessID, GetTickCount64]);
  ForceDirectories(Result);
  Result := IncludeTrailingPathDelimiter(Result);
end;

procedure TSettingsFormTest.SetUp;
begin
  FEvents := 0;
  FSaves := 0;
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
  S.ReadingScheme := 'night';  S.AutoTurnMode := 'page';  S.AutoPageSeconds := 90;
  S.SchemeBackColor := '#102030';  S.ClickToTurn := False;  S.BackgroundMode := 'tile';
  F.LoadFrom(S);
  AssertEquals(20, F.FontSizeEdit.Value);
  AssertEquals(1, F.ModeCombo.ItemIndex);
  AssertEquals('不显示', F.ScrollBarCombo.Text);
  AssertEquals(0, FEvents);                         // loading fires nothing
  AssertFalse('nor asks for a save', F.SaveTimer.Enabled);
  AssertEquals('夜间', F.SchemeCombo.Text);
  AssertEquals('按页', F.AutoModeCombo.Text);
  AssertEquals(90, F.AutoPageEdit.Value);
  AssertEquals('#102030', TyColorHex(F.BackColorButton.SelectedColor));
  AssertFalse(F.ClickToTurnCheck.Checked);
  AssertEquals('平铺', F.ImageModeCombo.Text);
  AssertEquals(10, F.AutoSpeedTrack.Position);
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
  F.ScrollBarCombo.ItemIndex := 0;  Expect('scroll bar', 8);
  F.ThemeCombo.ItemIndex := 2;      Expect('theme', 9);
  F.ModeCombo.ItemIndex := 1;       Expect('mode', 10);
  F.WheelLinesEdit.Value := 7;      Expect('wheel lines', 11);
  F.RestoreCheck.Checked := False;  Expect('restore', 12);
  F.LetterSpacingEdit.Value := 2;   Expect('letter spacing', 13);
  F.SchemeCombo.ItemIndex := 4;     Expect('scheme', 14);
  F.BackColorButton.SelectedColor := TyRGB($11, $22, $33);  Expect('background colour', 15);
  F.TextColorButton.SelectedColor := TyRGB($44, $55, $66);  Expect('text colour', 16);
  F.UsePicture(APicture);           Expect('picture', 17);
  AssertEquals(APicture, FLast.BackgroundImage);
  F.ImageClearButton.Click;         Expect('no picture', 18);
  AssertEquals('', FLast.BackgroundImage);
  F.ImageModeCombo.ItemIndex := 0;  Expect('picture placing', 19);
  F.ClickToTurnCheck.Checked := False;  Expect('click to turn', 20);
  F.AutoModeCombo.ItemIndex := 1;   Expect('auto turn mode', 21);
  F.AutoLineEdit.Value := 9;        Expect('seconds a line', 22);
  F.AutoPageEdit.Value := 77;       Expect('seconds a page', 23);
  F.AutoSpeedTrack.Position := 33;  Expect('scroll speed', 24);
  F.ScrollBarCombo.ItemIndex := 2;  Expect('scroll bar again', 25);
  AssertEquals(200, FLast.LineSpacingPct);
  AssertEquals(12, FLast.ParaSpacing);
  AssertEquals(0, FLast.IndentChars);
  AssertEquals(40, FLast.MarginLeft);
  AssertEquals(41, FLast.MarginRight);
  AssertEquals(42, FLast.MarginTop);
  AssertEquals(43, FLast.MarginBottom);
  AssertEquals('always', FLast.ScrollBarMode);
  AssertEquals(TyBuiltinThemeNames[2], FLast.ThemeName);
  AssertEquals('dark', FLast.ThemeMode);
  AssertEquals(7, FLast.WheelLines);
  AssertFalse(FLast.RestoreLastBook);
  AssertEquals(2, FLast.LetterSpacing);
  AssertEquals('custom', FLast.ReadingScheme);
  AssertEquals('#112233', FLast.SchemeBackColor);
  AssertEquals('#445566', FLast.SchemeTextColor);
  AssertEquals('', FLast.BackgroundImage);
  AssertEquals('center', FLast.BackgroundMode);
  AssertFalse(FLast.ClickToTurn);
  AssertEquals('page', FLast.AutoTurnMode);
  AssertEquals(9, FLast.AutoLineSeconds);
  AssertEquals(77, FLast.AutoPageSeconds);
  AssertEquals(33, FLast.AutoScrollSpeed);
  F.ScrollBarCombo.ItemIndex := 1;
  AssertEquals('auto', FLast.ScrollBarMode);
  F.AutoModeCombo.ItemIndex := 0;
  AssertEquals('line', FLast.AutoTurnMode);
  F.AutoModeCombo.ItemIndex := 2;
  AssertEquals('scroll', FLast.AutoTurnMode);
  F.SchemeCombo.ItemIndex := 0;
  AssertEquals('theme', FLast.ReadingScheme);
  F.ImageModeCombo.ItemIndex := 1;
  AssertEquals('stretch', FLast.BackgroundMode);
end;

procedure TSettingsFormTest.DefaultsButtonResets;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;  S.FontSize := 30;  S.WindowWidth := 1234;
  S.ThemeMode := 'dark';  S.FontName := '宋体';  S.LetterSpacing := 3;
  S.SidebarWidth := 345;  S.ReadingScheme := 'custom';  S.BackgroundImage := APicture;
  S.AutoTurnMode := 'line';
  F.LoadFrom(S);
  F.DefaultsButton.Click;
  AssertEquals('one event', 1, FEvents);
  AssertEquals(14, FLast.FontSize);
  AssertEquals(1234, FLast.WindowWidth);            // window geometry is not a preference to reset
  AssertEquals('nor is the sidebar', 345, FLast.SidebarWidth);
  AssertEquals('light', FLast.ThemeMode);
  AssertEquals('', FLast.FontName);
  AssertEquals('letter spacing has a control now', 0, FLast.LetterSpacing);
  AssertEquals('theme', FLast.ReadingScheme);
  AssertEquals('', FLast.BackgroundImage);
  AssertEquals('scroll', FLast.AutoTurnMode);
  AssertEquals('the controls show it', 14, F.FontSizeEdit.Value);
  AssertEquals(0, F.ModeCombo.ItemIndex);
  AssertEquals(rsDefaultFont, F.FontButton.Caption);
  AssertEquals(0, F.LetterSpacingEdit.Value);
  AssertFalse('and are enabled to match', F.BackColorButton.Enabled);
  AssertTrue(F.AutoSpeedTrack.Enabled);
  AssertTrue('a save waits', F.SaveTimer.Enabled);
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
  S.SidebarVisible := False;  S.SidebarWidth := 400;  S.SidebarTab := 2;
  S.WindowLeft := 11;  S.WindowTop := 22;  S.WindowWidth := 800;  S.WindowHeight := 600;
  S.WindowMaximized := True;
  F.LoadFrom(S);
  F.FontSizeEdit.Value := 18;
  T := FLast;
  AssertFalse(T.SidebarVisible);  AssertEquals(400, T.SidebarWidth);  AssertEquals(2, T.SidebarTab);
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
  Dir := NewDataDir;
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
    AssertEquals('not written at once', 14, Saved.FontSize);
    Dlg.SaveTimer.OnTimer(Dlg.SaveTimer);
    AssertTrue(LoadSettings(SettingsFileName, Saved) = jlOk);
    AssertEquals('written when the wait is over', 23, Saved.FontSize);
  finally
    Dlg.Free;
    Main.Free;
    OverrideDataDir(TestDataRoot);
    DeleteDirectory(Dir, False);
  end;
end;

procedure TSettingsFormTest.FivePages;
const
  Names: array[0..4] of string = ('外观', '配色', '翻页', '快捷键', '常规');
var
  I: Integer;
begin
  AssertEquals(Length(Names), F.Pages.PageCount);
  for I := 0 to High(Names) do
    AssertEquals(Names[I], F.Pages.Pages[I].Caption);
  AssertTrue(F.LetterSpacingEdit.Parent = F.LookPage);
  AssertTrue(F.SchemeCombo.Parent = F.SchemePage);
  AssertTrue(F.WheelLinesEdit.Parent = F.TurningPage);
  AssertTrue(F.ScrollBarCombo.Parent = F.TurningPage);
  AssertTrue(F.ShortcutsPage = F.Pages.Pages[3]);
  AssertTrue(F.RestoreCheck.Parent = F.GeneralPage);
end;

procedure TSettingsFormTest.LetterSpacingHasAControl;
var
  S: TReaderSettings;
begin
  AssertEquals(0, F.LetterSpacingEdit.MinValue);
  AssertEquals(10, F.LetterSpacingEdit.MaxValue);
  S := DefaultSettings;
  S.LetterSpacing := 3;
  F.LoadFrom(S);
  AssertEquals('shows it', 3, F.LetterSpacingEdit.Value);
  AssertEquals(3, F.Current.LetterSpacing);
  F.LetterSpacingEdit.Value := 6;
  AssertEquals(1, FEvents);
  AssertEquals(6, FLast.LetterSpacing);
  AssertEquals(6, F.Current.LetterSpacing);
end;

procedure TSettingsFormTest.CustomColourControlsOnlyForCustom;

  procedure Expect(const AWhat: string; AOn, AClearOn: Boolean);
  begin
    AssertEquals(AWhat + ': background colour', AOn, F.BackColorButton.Enabled);
    AssertEquals(AWhat + ': text colour', AOn, F.TextColorButton.Enabled);
    AssertEquals(AWhat + ': choose picture', AOn, F.ImageButton.Enabled);
    AssertEquals(AWhat + ': no picture', AClearOn, F.ImageClearButton.Enabled);
    AssertEquals(AWhat + ': picture path', AOn, F.ImagePathLabel.Enabled);
    AssertEquals(AWhat + ': picture placing', AOn, F.ImageModeCombo.Enabled);
  end;

var
  S: TReaderSettings;
  Scheme: string;
begin
  S := DefaultSettings;
  S.BackgroundImage := APicture;
  for Scheme in ['theme', 'paper', 'green', 'night'] do
  begin
    S.ReadingScheme := Scheme;
    F.LoadFrom(S);
    Expect(Scheme, False, False);
  end;
  S.ReadingScheme := 'custom';
  F.LoadFrom(S);
  Expect('custom', True, True);
  F.SchemeCombo.ItemIndex := 1;
  Expect('switched to paper', False, False);
  F.SchemeCombo.ItemIndex := 4;
  Expect('back to custom', True, True);
  F.ImageClearButton.Click;
  Expect('custom without a picture', True, False);
end;

procedure TSettingsFormTest.PreviewShowsTheScheme;

  procedure Expect(const AWhat, AStyle: string);
  begin
    AssertEquals(AWhat, AStyle, F.Preview.StyleOverride);
  end;

var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  F.LoadFrom(S);
  AssertEquals(rsSchemeSample, F.Preview.Caption);
  Expect('the theme''s own page', 'background: var(--input-bg);');
  S.ReadingScheme := 'paper';
  F.LoadFrom(S);
  Expect('paper', 'background: #F4ECD8; color: #3A3226;');
  F.SchemeCombo.ItemIndex := 2;
  Expect('green', 'background: #CCE8CF; color: #1F3A24;');
  F.SchemeCombo.ItemIndex := 3;
  Expect('night', 'background: #1B1D22; color: #9DA3AE;');
  S.ReadingScheme := 'custom';  S.SchemeBackColor := '#102030';  S.SchemeTextColor := '#A0B0C0';
  F.LoadFrom(S);
  Expect('custom', 'background: #102030; color: #A0B0C0;');
  F.BackColorButton.SelectedColor := TyRGB($11, $22, $33);
  Expect('a new background colour', 'background: #112233; color: #A0B0C0;');
  F.TextColorButton.SelectedColor := TyRGB($44, $55, $66);
  Expect('a new text colour', 'background: #112233; color: #445566;');
  F.SchemeCombo.ItemIndex := 0;
  Expect('back to the theme', 'background: var(--input-bg);');
end;

procedure TSettingsFormTest.ChosenPictureIsShown;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.ReadingScheme := 'custom';
  F.LoadFrom(S);
  AssertEquals('none yet', rsNoPicture, F.ImagePathLabel.Caption);
  F.UsePicture(APicture);
  AssertEquals(APicture, F.ImagePathLabel.Caption);
  AssertEquals(APicture, F.ImagePathLabel.Hint);
  AssertEquals(APicture, FLast.BackgroundImage);
  AssertEquals(APicture, F.Current.BackgroundImage);
  AssertTrue(F.ImageClearButton.Enabled);
  F.ImageClearButton.Click;
  AssertEquals(rsNoPicture, F.ImagePathLabel.Caption);
  AssertEquals('', FLast.BackgroundImage);
  S.BackgroundImage := APicture;
  F.LoadFrom(S);
  AssertEquals('loaded', APicture, F.ImagePathLabel.Caption);
end;

procedure TSettingsFormTest.OnlyTheCurrentSpeedControlIsEnabled;

  procedure Expect(const AWhat: string; ALine, APage, AScroll: Boolean);
  begin
    AssertEquals(AWhat + ': seconds a line', ALine, F.AutoLineEdit.Enabled);
    AssertEquals(AWhat + ': seconds a page', APage, F.AutoPageEdit.Enabled);
    AssertEquals(AWhat + ': scroll speed', AScroll, F.AutoSpeedTrack.Enabled);
  end;

var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.AutoTurnMode := 'line';
  F.LoadFrom(S);
  Expect('line', True, False, False);
  S.AutoTurnMode := 'page';
  F.LoadFrom(S);
  Expect('page', False, True, False);
  S.AutoTurnMode := 'scroll';
  F.LoadFrom(S);
  Expect('scroll', False, False, True);
  F.AutoModeCombo.ItemIndex := 0;
  Expect('switched to line', True, False, False);
  F.AutoModeCombo.ItemIndex := 1;
  Expect('switched to page', False, True, False);
end;

procedure TSettingsFormTest.SpeedLabelFollowsTheTrack;
var
  S: TReaderSettings;
begin
  AssertEquals(1, F.AutoSpeedTrack.Min);
  AssertEquals(60, F.AutoSpeedTrack.Max);
  S := DefaultSettings;
  S.AutoScrollSpeed := 12;
  F.LoadFrom(S);
  AssertEquals(Format(rsScrollSpeed, [12]), F.AutoSpeedValue.Caption);
  F.AutoSpeedTrack.Position := 25;
  AssertEquals(Format(rsScrollSpeed, [25]), F.AutoSpeedValue.Caption);
  AssertEquals(25, FLast.AutoScrollSpeed);
end;

{ #45: one list of the fields the dialog edits. Every control reaches Current, and
  CopyEditedFields takes exactly the fields the controls edit, no more. }
procedure TSettingsFormTest.EditedFieldListIsComplete;
var
  Edited, Copied: TReaderSettings;
begin
  F.LoadFrom(DefaultSettings);
  ChangeEveryControl;
  Edited := F.Current;
  AssertEquals('every field the dialog edits reaches Current', DialogFields,
    ChangedFields(DefaultSettings, Edited));
  F.LoadFrom(DefaultSettings);
  F.LoadFrom(Edited);
  AssertEquals('LoadFrom shows every field', '', ChangedFields(Edited, F.Current));
  // and the fields it does not edit, changed too, stay out of the copy
  Edited.Shortcuts[cmOpen] := [scCtrl or VK_A];
  Edited.WindowLeft := 5;  Edited.WindowTop := 6;  Edited.WindowWidth := 700;
  Edited.WindowHeight := 500;  Edited.WindowMaximized := True;
  Edited.SidebarVisible := False;  Edited.SidebarWidth := 400;  Edited.SidebarTab := 1;
  AssertEquals('the test changes every field', SortedWords(DialogFields + ' ' + OtherFields),
    SortedWords(ChangedFields(DefaultSettings, Edited)));
  Copied := DefaultSettings;
  CopyEditedFields(Copied, Edited);
  AssertEquals('the copy takes the dialog''s fields', DialogFields,
    ChangedFields(DefaultSettings, Copied));
  AssertEquals('and no other', OtherFields, ChangedFields(Copied, Edited));
end;

{ #43: a change applies at once; the file is written half a second after the last change,
  or when the dialog closes. }
procedure TSettingsFormTest.SavesAreDebounced;
var
  I: Integer;
begin
  F.LoadFrom(DefaultSettings);
  F.OnSaveSettings := @SaveAsked;
  AssertFalse('loading asks for nothing', F.SaveTimer.Enabled);
  for I := 1 to 5 do
    F.FontSizeEdit.Value := 14 + I;
  AssertEquals('every change applies', 5, FEvents);
  AssertEquals(19, FLast.FontSize);
  AssertEquals('none saves yet', 0, FSaves);
  AssertTrue('a save waits', F.SaveTimer.Enabled);
  AssertEquals('half a second after the last change', 500, F.SaveTimer.Interval);
  F.SaveTimer.OnTimer(F.SaveTimer);
  AssertEquals('one save for the five', 1, FSaves);
  AssertFalse('nothing waits now', F.SaveTimer.Enabled);
  F.LineSpacingEdit.Value := 200;
  AssertEquals(1, FSaves);
  F.Close;
  AssertEquals('closing saves at once', 2, FSaves);
  AssertFalse(F.SaveTimer.Enabled);
  F.Close;
  AssertEquals('nothing changed, nothing saved', 2, FSaves);
end;

{ #44: a number typed but not committed when the dialog closes is applied and written. }
procedure TSettingsFormTest.ClosingCommitsATypedNumber;
var
  Dir: string;
  Main: TMainFormAccess;
  Dlg: TSettingsForm;
  Saved: TReaderSettings;
begin
  Dir := NewDataDir;
  OverrideDataDir(Dir);
  Main := nil;
  Dlg := nil;
  try
    Main := TMainFormAccess.Create(nil);
    Dlg := Main.CreateSettingsDialog;
    Dlg.ActiveControl := Dlg.FontSizeEdit;
    Dlg.FontSizeEdit.SelectAll;
    Dlg.FontSizeEdit.SelText := '20';
    AssertEquals('typed', '20', Dlg.FontSizeEdit.Text);
    AssertEquals('not committed', 14, Dlg.FontSizeEdit.Value);
    AssertEquals('nor applied', 14, Main.Settings.FontSize);
    Dlg.Close;
    AssertEquals(20, Dlg.Current.FontSize);
    AssertEquals('applied', 20, Main.Settings.FontSize);
    AssertTrue(LoadSettings(SettingsFileName, Saved) = jlOk);
    AssertEquals('and written at once', 20, Saved.FontSize);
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
  TPanelAccess = class(TTyCustomPanel);
  TTrackAccess = class(TTyCustomTrackBar);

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
    else if AControl is TTyCustomPanel then
      TPanelAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomTrackBar then
      TTrackAccess(AControl).RenderTo(ACanvas, R, 96)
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

const
  PageNames: array[0..4] of string = ('look', 'scheme', 'turning', 'shortcuts', 'general');
var
  Ctrl: TTyStyleController;
  S: TReaderSettings;
  I: Integer;
begin
  S := DefaultSettings;
  S.FontName := 'Microsoft YaHei UI';
  // every control of the colour page enabled, the picture path long enough to be cut
  S.ReadingScheme := 'custom';
  S.BackgroundImage := 'D:\Pictures\Backgrounds\Paper textures\Scanned at 600 dpi\2026 ' +
    'collection\warm paper, fine grain.jpg';
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    F.Controller := Ctrl;
    Ctrl.Mode := 'light';
    F.LoadFrom(S);
    AssertEquals(Length(PageNames), F.Pages.PageCount);
    for I := 0 to High(PageNames) do
    begin
      ShowPage(I);
      Save('settings-' + PageNames[I] + '-light.png');
    end;
    // a preset: the custom controls disabled, the preview in its colours
    Ctrl.Mode := 'dark';
    S.ThemeMode := 'dark';
    S.ReadingScheme := 'night';
    F.LoadFrom(S);
    ShowPage(1);
    Save('settings-scheme-dark.png');
    F.Controller := nil;
  finally
    Ctrl.Free;
  end;
  AssertEquals('the global mode is untouched', 'light', TyDefaultController.Mode);
  AssertTrue(FileExists(LookSampleDir + 'settings-scheme-dark.png'));
end;

initialization
  RegisterTest(TSettingsFormTest);

end.
