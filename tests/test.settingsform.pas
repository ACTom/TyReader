unit test.settingsform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, FileUtil, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.BuiltinThemes, tyControls.Form,
  tyControls.TyLabel, tyControls.Button, tyControls.SpinEdit, tyControls.Edit,
  tyControls.ComboBox, tyControls.CheckBox, tyControls.TabStrip, tyControls.TabSheet,
  tyControls.PageControl, tyControls.Panel, tyControls.TrackBar, tyControls.ColorButton,
  tyControls.ListView, tyControls.ListBox, tyControls.HotKey, tyControls.ScrollBar,
  tyreader.paths, tyreader.jsonfile, tyreader.commands, tyreader.settings, tyreader.strings,
  tyreader.mainform, tyreader.settingsform, tyreader.speech, test.view, test.support, test.speech;

type
  TSettingsFormTest = class(TTestCase)
  private
    F: TSettingsForm;
    FEvents: Integer;
    FSaves: Integer;
    FLast: TReaderSettings;
    FConfirms: Integer;     // questions asked through OnConfirm
    FAsked: string;         // the last one
    FAnswer: Boolean;       // what they get
    procedure SettingsChanged(Sender: TObject; const ASettings: TReaderSettings);
    procedure SaveAsked(Sender: TObject);
    function ConfirmAsked(const AText: string): Boolean;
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
    procedure SixPages;
    procedure LetterSpacingHasAControl;
    procedure CustomColourControlsOnlyForCustom;
    procedure PreviewShowsTheScheme;
    procedure ChosenPictureIsShown;
    procedure OnlyTheCurrentSpeedControlIsEnabled;
    procedure SpeedLabelFollowsTheTrack;
    procedure EditedFieldListIsComplete;
    procedure SavesAreDebounced;
    procedure ClosingCommitsATypedNumber;
    procedure ListShowsEveryCommand;
    procedure ListShowsTheKeysInEffect;
    procedure AddAKey;
    procedure KeysThatCannotBeAdded;
    procedure TypingKeysOnlyForReadingCommands;
    procedure TakenKeyAsksAndMoves;
    procedure RemoveAKey;
    procedure ResetOneAndAll;
    procedure ShortcutsAppliedLive;
    procedure WritesDialogSample;
    procedure SpeechPageFollowsTheEngine;
    procedure SpeechControlsRoundTrip;
    procedure HanConversionRoundTrips;
    procedure NewControlsFire;
    procedure SampleButtonAsksTheOwner;
    procedure GeneralPageHasTrayAndBossKey;
    procedure GeneralPageRoundTrips;
    procedure BossKeyNeedsAModifier;
    procedure BossKeyRowFollowsSupport;
    procedure GeneralPageHasRestReminder;
    procedure PunctuationAndKeypadKeysCanBeAdded;
    procedure BossKeyUsedByACommandIsRefused;
  end;

implementation

type
  { Reaches the main form's protected dialog factory, the part of actSettings before ShowModal;
    reads aloud with a fake engine, never the platform's. }
  TMainFormAccess = class(TMainForm)
  protected
    function CreateSpeechEngine: TSpeechEngine; override;
  end;

  { The key field's rule, which a key pressed in it goes through. }
  THotKeyAccess = class(TTyHotKey);

function TMainFormAccess.CreateSpeechEngine: TSpeechEngine;
begin
  Result := TFakeSpeech.Create;
end;

const
  { The fields the dialog edits, in TReaderSettings' order. }
  DialogFields = 'ThemeName ThemeMode FontName FontSize LineSpacingPct ParaSpacing IndentChars ' +
    'LetterSpacing MarginLeft MarginRight MarginTop MarginBottom WheelLines ScrollBarMode ' +
    'ReadingScheme SchemeBackColor SchemeTextColor BackgroundImage BackgroundMode ClickToTurn ' +
    'AutoTurnMode AutoLineSeconds AutoPageSeconds AutoScrollSpeed Shortcuts RestoreLastBook ' +
    'HanConversion SpeechVoice SpeechRate SpeechVolume ShowTrayIcon CloseToTray BossKeyEnabled ' +
    'BossKey RestReminder RestHours';
  { Every other field. }
  OtherFields = 'WindowLeft WindowTop WindowWidth WindowHeight WindowMaximized ' +
    'SidebarVisible SidebarWidth SidebarTab';
  APicture = 'C:\pictures\paper.png';
  KeyF5 = VK_F1 + 4;
  KeyF6 = VK_F1 + 5;
  KeyCtrlB = scCtrl or (VK_A + 1);
  KeyCtrlF = scCtrl or (VK_A + 5);
  KeyCtrlK = scCtrl or (VK_A + 10);
  KeyCtrlQ = scCtrl or (VK_A + 16);
  KeyCtrlAltB = scCtrl or scAlt or (VK_A + 1);

{ AKeys as the settings file writes them, ',' between. }
function KeysOf(const AKeys: TShortcuts): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(AKeys) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + ShortcutToText(AKeys[I]);
  end;
end;

{ What the field shows for AKey. }
function Shown(AKey: Word): string;
begin
  Result := TTyHotKey.ShortCutText(AKey);
end;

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
  Check(A.HanConversion <> B.HanConversion, 'HanConversion');
  Check(A.SpeechVoice <> B.SpeechVoice, 'SpeechVoice');
  Check(A.SpeechRate <> B.SpeechRate, 'SpeechRate');
  Check(A.SpeechVolume <> B.SpeechVolume, 'SpeechVolume');
  Check(A.ShowTrayIcon <> B.ShowTrayIcon, 'ShowTrayIcon');
  Check(A.CloseToTray <> B.CloseToTray, 'CloseToTray');
  Check(A.BossKeyEnabled <> B.BossKeyEnabled, 'BossKeyEnabled');
  Check(A.BossKey <> B.BossKey, 'BossKey');
  Check(A.RestReminder <> B.RestReminder, 'RestReminder');
  Check(A.RestHours <> B.RestHours, 'RestHours');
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

function TSettingsFormTest.ConfirmAsked(const AText: string): Boolean;
begin
  Inc(FConfirms);
  FAsked := AText;
  Result := FAnswer;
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
  F.ShortcutList.ItemIndex := Ord(cmToggleMode);
  F.HotKeyEdit.HotKey := scCtrl or scShift or (VK_A + 3);   // Ctrl+Shift+D, no one's
  F.AddKeyButton.Click;
  F.RestoreCheck.Checked := False;
  F.HanCombo.ItemIndex := 2;
  F.LoadVoices(True, ['Voice A', 'Voice B']);
  F.VoiceCombo.ItemIndex := 2;
  F.RateTrack.Position := 4;
  F.VolumeTrack.Position := 55;
  F.ShowTrayCheck.Checked := True;
  F.CloseToTrayCheck.Checked := True;
  F.BossKeyCheck.Checked := True;
  F.BossKeyEdit.HotKey := KeyCtrlAltB;
  F.RestReminderCheck.Checked := True;
  F.RestHoursEdit.Value := 3;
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
  FConfirms := 0;
  FAsked := '';
  FAnswer := False;
  F := TSettingsForm.Create(nil);
  F.OnSettingsChanged := @SettingsChanged;
  F.OnConfirm := @ConfirmAsked;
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
  F.ShortcutList.ItemIndex := Ord(cmAutoTurn);
  F.HotKeyEdit.HotKey := KeyF6;     Expect('a key recorded, not yet added', 25);
  F.AddKeyButton.Click;             Expect('add a key', 26);
  F.ShortcutKeys.ItemIndex := 0;
  F.RemoveKeyButton.Click;          Expect('remove a key', 27);
  AssertEquals('F6', KeysOf(FLast.Shortcuts[cmAutoTurn]));
  F.ResetCommandButton.Click;       Expect('reset one command', 28);
  AssertEquals('F5', KeysOf(FLast.Shortcuts[cmAutoTurn]));
  F.AddKeyButton.Click;             Expect('add it again', 29);
  F.ResetAllKeysButton.Click;       Expect('reset every command', 30);
  AssertEquals('F5', KeysOf(FLast.Shortcuts[cmAutoTurn]));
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
  S.Shortcuts[cmFind] := [KeyCtrlK];
  F.LoadFrom(S);
  AssertEquals(Shown(KeyCtrlK), F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
  F.DefaultsButton.Click;
  AssertEquals('one event', 1, FEvents);
  AssertEquals('the shortcuts too', 'Ctrl+F', KeysOf(FLast.Shortcuts[cmFind]));
  AssertEquals('and the page shows them', Shown(KeyCtrlF),
    F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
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

procedure TSettingsFormTest.SixPages;
const
  Names: array[0..5] of string = ('外观', '配色', '翻页', '朗读', '快捷键', '常规');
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
  AssertTrue(F.SpeechPage = F.Pages.Pages[3]);
  AssertTrue(F.VoiceCombo.Parent = F.SpeechPage);
  AssertTrue(F.RateTrack.Parent = F.SpeechPage);
  AssertTrue(F.VolumeTrack.Parent = F.SpeechPage);
  AssertTrue(F.SampleButton.Parent = F.SpeechPage);
  AssertTrue(F.HanCombo.Parent = F.LookPage);
  AssertTrue(F.ShortcutsPage = F.Pages.Pages[4]);
  AssertTrue(F.ShortcutList.Parent = F.ShortcutsPage);
  AssertTrue(F.ShortcutKeys.Parent = F.ShortcutsPage);
  AssertTrue(F.HotKeyEdit.Parent = F.ShortcutsPage);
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

procedure TSettingsFormTest.ListShowsEveryCommand;
var
  C: TCommand;
begin
  F.LoadFrom(DefaultSettings);
  AssertEquals('a row a command', Ord(High(TCommand)) + 1, F.ShortcutList.Items.Count);
  AssertEquals('two columns', 2, F.ShortcutList.ColumnCount);
  AssertEquals('命令', F.ShortcutList.Column[0].Text);
  AssertEquals('快捷键', F.ShortcutList.Column[1].Text);
  for C := Low(TCommand) to High(TCommand) do
    AssertEquals(CommandKey(C), CommandName(C), F.ShortcutList.Items[Ord(C)].Caption);
  AssertEquals('下一页', F.ShortcutList.Items[Ord(cmNextPage)].Caption);
  AssertEquals('the keys as the field shows them',
    Format('%s、%s、%s', [Shown(VK_NEXT), Shown(VK_RIGHT), Shown(VK_SPACE)]),
    F.ShortcutList.Items[Ord(cmNextPage)].SubItems[0]);
  AssertEquals(Shown(KeyCtrlF), F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
  AssertEquals('none', '—', F.ShortcutList.Items[Ord(cmSettings)].SubItems[0]);
  AssertEquals('—', rsShortcutNone);
  AssertTrue('read-only', F.ShortcutList.ReadOnly);
  AssertTrue('whole rows', F.ShortcutList.RowSelect);
  AssertTrue('bare keys too', F.HotKeyEdit.InvalidKeys = []);
  AssertEquals('在框里按下组合键，再点“添加”。Esc、Enter、Tab、Backspace 不能用作快捷键。' +
    '除翻页、移动和复制当前页外，其他命令的快捷键要带 Ctrl 或 Alt，或用 F1–F24，' +
    '但不能用 Ctrl+C、Ctrl+V 这类编辑键。', rsShortcutHelp);
  AssertEquals(rsShortcutHelp, F.ShortcutHelp.Caption);
  // the selected command's keys, one a row
  F.ShortcutList.ItemIndex := Ord(cmNextPage);
  AssertEquals(3, F.ShortcutKeys.Count);
  AssertEquals(Shown(VK_NEXT), F.ShortcutKeys.Items[0]);
  AssertEquals(Shown(VK_RIGHT), F.ShortcutKeys.Items[1]);
  AssertEquals(Shown(VK_SPACE), F.ShortcutKeys.Items[2]);
  AssertEquals('the first selected', 0, F.ShortcutKeys.ItemIndex);
  F.ShortcutList.ItemIndex := Ord(cmSettings);
  AssertEquals('none, no rows', 0, F.ShortcutKeys.Count);
  AssertFalse('nothing to remove', F.RemoveKeyButton.Enabled);
  F.ShortcutList.ItemIndex := -1;
  AssertEquals('no command, no rows', 0, F.ShortcutKeys.Count);
  AssertEquals('showing fires nothing', 0, FEvents);
end;

{ #3 review: a settings file edited by hand can give a key to two commands, or list it twice;
  the page shows the keys as TMainForm.ApplyShortcuts puts them in effect. }
procedure TSettingsFormTest.ListShowsTheKeysInEffect;
var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.Shortcuts[cmFind] := [KeyCtrlF, KeyCtrlB, 0, KeyCtrlF];   // the bookmark command, earlier, has Ctrl+B
  S.Shortcuts[cmCopyPage] := [scCtrl or (VK_A + 14)];         // Ctrl+O: open's
  F.LoadFrom(S);
  AssertEquals('the first command in order keeps a key', Shown(KeyCtrlF),
    F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
  AssertEquals(Shown(KeyCtrlB), F.ShortcutList.Items[Ord(cmAddBookmark)].SubItems[0]);
  AssertEquals('—', F.ShortcutList.Items[Ord(cmCopyPage)].SubItems[0]);
  AssertEquals('Ctrl+F', KeysOf(F.Current.Shortcuts[cmFind]));
  AssertEquals('', KeysOf(F.Current.Shortcuts[cmCopyPage]));
  AssertEquals('Ctrl+O', KeysOf(F.Current.Shortcuts[cmOpen]));
  F.ShortcutList.ItemIndex := Ord(cmFind);
  AssertEquals(1, F.ShortcutKeys.Count);
  // the key the file gave find too is the bookmark's: adding it asks
  F.HotKeyEdit.HotKey := KeyCtrlB;
  AssertTrue(F.AddKeyButton.Enabled);
  F.AddKeyButton.Click;
  AssertEquals('asked', 1, FConfirms);
  AssertEquals('and refused: nothing changes', 0, FEvents);
end;

procedure TSettingsFormTest.AddAKey;
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmAutoTurn);
  AssertFalse('nothing recorded yet', F.AddKeyButton.Enabled);
  F.HotKeyEdit.HotKey := KeyF6;
  AssertTrue(F.AddKeyButton.Enabled);
  AssertEquals('recording is no change', 0, FEvents);
  F.AddKeyButton.Click;
  AssertEquals('one change', 1, FEvents);
  AssertEquals('F5,F6', KeysOf(FLast.Shortcuts[cmAutoTurn]));
  AssertEquals('F5,F6', KeysOf(F.Current.Shortcuts[cmAutoTurn]));
  AssertEquals('F6 was free', 0, FConfirms);
  AssertTrue('a save waits', F.SaveTimer.Enabled);
  AssertEquals(Format('%s、%s', [Shown(KeyF5), Shown(KeyF6)]),
    F.ShortcutList.Items[Ord(cmAutoTurn)].SubItems[0]);
  AssertEquals(2, F.ShortcutKeys.Count);
  AssertEquals(Shown(KeyF6), F.ShortcutKeys.Items[1]);
  AssertEquals('the new key selected', 1, F.ShortcutKeys.ItemIndex);
  // the same key again: nothing
  AssertFalse('it has it', F.AddKeyButton.Enabled);
  F.AddKeyButtonClick(F.AddKeyButton);
  AssertEquals(1, FEvents);
  AssertEquals('F5,F6', KeysOf(F.Current.Shortcuts[cmAutoTurn]));
  // another command may take it, but not without asking
  F.ShortcutList.ItemIndex := Ord(cmToggleMode);
  AssertTrue(F.AddKeyButton.Enabled);
end;

{ Esc, Enter, Tab and Backspace on their own are the dialog's and the field's (rsShortcutHelp);
  a key the settings file has no name for would be lost when it is written (the punctuation and
  keypad keys have names since phase 4). }
procedure TSettingsFormTest.KeysThatCannotBeAdded;
const
  Refused: array[0..4] of Word = (VK_ESCAPE, VK_RETURN, VK_TAB, VK_BACK, 0);
var
  I: Integer;
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmSettings);
  for I := 0 to High(Refused) do
  begin
    F.HotKeyEdit.HotKey := Refused[I];
    AssertFalse(IntToStr(Refused[I]), F.AddKeyButton.Enabled);
    F.AddKeyButtonClick(F.AddKeyButton);
  end;
  AssertEquals(0, FEvents);
  AssertEquals('', KeysOf(F.Current.Shortcuts[cmSettings]));
  // with a modifier they are keys like any other
  F.HotKeyEdit.HotKey := scCtrl or VK_RETURN;
  AssertTrue(F.AddKeyButton.Enabled);
  F.AddKeyButton.Click;
  AssertEquals(1, FEvents);
  AssertEquals('Ctrl+Enter', KeysOf(FLast.Shortcuts[cmSettings]));
  // no command selected: nowhere to add
  F.ShortcutList.ItemIndex := -1;
  F.HotKeyEdit.HotKey := KeyF6;
  AssertFalse(F.AddKeyButton.Enabled);
  F.AddKeyButtonClick(F.AddKeyButton);
  AssertEquals(1, FEvents);
end;

{ Controller's ruling (Task 11): a command that works wherever the focus is gets no key that
  types or edits in the find box or a field -- a bare or shifted letter, digit or punctuation
  key, Space, Del, Home, End, the arrows, PgUp, PgDn -- only one with Ctrl or Alt, a function key
  or Ins; a reading command, whose keys act on the page only, may have any. rsShortcutHelp says
  so. }
procedure TSettingsFormTest.TypingKeysOnlyForReadingCommands;
const
  KeyK = VK_A + 10;
  Refused: array[0..10] of Word = (KeyK, scShift or KeyK, VK_0, VK_SPACE, VK_DELETE, VK_HOME,
    VK_LEFT, VK_NEXT, scShift or VK_INSERT, scShift or VK_DELETE, scCtrl or VK_DELETE);
  Allowed: array[0..5] of Word = (scAlt or VK_DELETE, scAlt or KeyK, scCtrl or scShift or KeyK,
    KeyF6, scShift or KeyF6, VK_INSERT);
var
  S: TReaderSettings;
  I: Integer;
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmFind);
  for I := 0 to High(Refused) do
  begin
    F.HotKeyEdit.HotKey := Refused[I];
    AssertFalse('find: ' + ShortcutToText(Refused[I]), F.AddKeyButton.Enabled);
    F.AddKeyButtonClick(F.AddKeyButton);
  end;
  AssertEquals('nothing added', 0, FEvents);
  AssertEquals('Ctrl+F', KeysOf(F.Current.Shortcuts[cmFind]));
  for I := 0 to High(Allowed) do
  begin
    F.HotKeyEdit.HotKey := Allowed[I];
    AssertTrue('find: ' + ShortcutToText(Allowed[I]), F.AddKeyButton.Enabled);
  end;
  // the same keys are a reading command's to have, or to keep from a global one
  F.ShortcutList.ItemIndex := Ord(cmNextPage);
  F.HotKeyEdit.HotKey := KeyK;
  AssertTrue('the page''s', F.AddKeyButton.Enabled);
  F.AddKeyButton.Click;
  AssertEquals(1, FEvents);
  AssertEquals('PgDn,Right,Space,K', KeysOf(FLast.Shortcuts[cmNextPage]));
  F.HotKeyEdit.HotKey := VK_ESCAPE;
  AssertFalse('but not Esc alone', F.AddKeyButton.Enabled);
  F.ShortcutList.ItemIndex := Ord(cmFullScreen);
  F.HotKeyEdit.HotKey := VK_SPACE;
  AssertFalse('no taking Space from the page', F.AddKeyButton.Enabled);
  F.AddKeyButtonClick(F.AddKeyButton);
  AssertEquals('nothing asked', 0, FConfirms);
  AssertEquals(1, FEvents);
  // a file edited by hand: a typing key it gives find is not shown, nor in effect
  S := DefaultSettings;
  S.Shortcuts[cmFind] := [KeyK, KeyCtrlF];
  F.LoadFrom(S);
  AssertEquals(Shown(KeyCtrlF), F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
  AssertEquals('Ctrl+F', KeysOf(F.Current.Shortcuts[cmFind]));
  AssertTrue('the help line says so', Pos('Ctrl 或 Alt', rsShortcutHelp) > 0);
end;

procedure TSettingsFormTest.TakenKeyAsksAndMoves;
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmFind);
  F.HotKeyEdit.HotKey := KeyCtrlB;
  FAnswer := False;
  F.AddKeyButton.Click;
  AssertEquals('asked', 1, FConfirms);
  AssertEquals(Format('%s 已经用于“加书签”。改给现在这个命令吗？', [Shown(KeyCtrlB)]), FAsked);
  AssertEquals(Format(rsShortcutTaken, [Shown(KeyCtrlB), rsCmdAddBookmark]), FAsked);
  AssertEquals('no: nothing changes', 0, FEvents);
  AssertEquals('Ctrl+F', KeysOf(F.Current.Shortcuts[cmFind]));
  AssertEquals('Ctrl+B', KeysOf(F.Current.Shortcuts[cmAddBookmark]));
  AssertFalse('nor waits to be saved', F.SaveTimer.Enabled);
  FAnswer := True;
  F.AddKeyButton.Click;
  AssertEquals(2, FConfirms);
  AssertEquals('yes: one change', 1, FEvents);
  AssertEquals('Ctrl+F,Ctrl+B', KeysOf(FLast.Shortcuts[cmFind]));
  AssertEquals('moved', '', KeysOf(FLast.Shortcuts[cmAddBookmark]));
  AssertEquals(Format('%s、%s', [Shown(KeyCtrlF), Shown(KeyCtrlB)]),
    F.ShortcutList.Items[Ord(cmFind)].SubItems[0]);
  AssertEquals('—', F.ShortcutList.Items[Ord(cmAddBookmark)].SubItems[0]);
end;

procedure TSettingsFormTest.RemoveAKey;
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmNextPage);
  F.ShortcutKeys.ItemIndex := 1;   // Right
  AssertTrue(F.RemoveKeyButton.Enabled);
  F.RemoveKeyButton.Click;
  AssertEquals(1, FEvents);
  AssertEquals('PgDn,Space', KeysOf(FLast.Shortcuts[cmNextPage]));
  AssertEquals(Format('%s、%s', [Shown(VK_NEXT), Shown(VK_SPACE)]),
    F.ShortcutList.Items[Ord(cmNextPage)].SubItems[0]);
  AssertEquals(2, F.ShortcutKeys.Count);
  AssertEquals('the next key takes the row', 1, F.ShortcutKeys.ItemIndex);
  F.RemoveKeyButton.Click;
  AssertEquals('PgDn', KeysOf(FLast.Shortcuts[cmNextPage]));
  AssertEquals('the last row left', 0, F.ShortcutKeys.ItemIndex);
  F.RemoveKeyButton.Click;
  AssertEquals(3, FEvents);
  AssertEquals('', KeysOf(FLast.Shortcuts[cmNextPage]));
  AssertEquals('—', F.ShortcutList.Items[Ord(cmNextPage)].SubItems[0]);
  AssertEquals(0, F.ShortcutKeys.Count);
  AssertFalse('nothing left to remove', F.RemoveKeyButton.Enabled);
  F.RemoveKeyButtonClick(F.RemoveKeyButton);
  AssertEquals(3, FEvents);
  AssertEquals('the others keep theirs', 'PgUp,Left', KeysOf(F.Current.Shortcuts[cmPrevPage]));
end;

procedure TSettingsFormTest.ResetOneAndAll;
var
  C: TCommand;
begin
  F.LoadFrom(DefaultSettings);
  AssertFalse('every command has its defaults', F.ResetAllKeysButton.Enabled);
  // auto turn on F6 instead of F5
  F.ShortcutList.ItemIndex := Ord(cmAutoTurn);
  AssertFalse('it has its defaults', F.ResetCommandButton.Enabled);
  F.RemoveKeyButton.Click;
  F.HotKeyEdit.HotKey := KeyF6;
  F.AddKeyButton.Click;
  // find takes the bookmark command's Ctrl+B
  F.ShortcutList.ItemIndex := Ord(cmFind);
  F.HotKeyEdit.HotKey := KeyCtrlB;
  FAnswer := True;
  F.AddKeyButton.Click;
  AssertEquals(3, FEvents);
  AssertEquals(1, FConfirms);
  AssertTrue(F.ResetAllKeysButton.Enabled);
  // one command back to its defaults
  F.ShortcutList.ItemIndex := Ord(cmAutoTurn);
  AssertTrue(F.ResetCommandButton.Enabled);
  F.ResetCommandButton.Click;
  AssertEquals(4, FEvents);
  AssertEquals('F5', KeysOf(FLast.Shortcuts[cmAutoTurn]));
  AssertEquals('F5 was free', 1, FConfirms);
  AssertFalse(F.ResetCommandButton.Enabled);
  AssertEquals(Shown(KeyF5), F.ShortcutList.Items[Ord(cmAutoTurn)].SubItems[0]);
  // a default key another command has now is taken back as any key is added: asked
  F.ShortcutList.ItemIndex := Ord(cmAddBookmark);
  FAnswer := False;
  F.ResetCommandButton.Click;
  AssertEquals(2, FConfirms);
  AssertEquals(Format(rsShortcutTaken, [Shown(KeyCtrlB), rsCmdFind]), FAsked);
  AssertEquals('no: it stays with find', 4, FEvents);
  AssertEquals('Ctrl+F,Ctrl+B', KeysOf(F.Current.Shortcuts[cmFind]));
  AssertEquals('', KeysOf(F.Current.Shortcuts[cmAddBookmark]));
  FAnswer := True;
  F.ResetCommandButton.Click;
  AssertEquals(3, FConfirms);
  AssertEquals(5, FEvents);
  AssertEquals('Ctrl+B', KeysOf(FLast.Shortcuts[cmAddBookmark]));
  AssertEquals('Ctrl+F', KeysOf(FLast.Shortcuts[cmFind]));
  // every command back
  F.ShortcutList.ItemIndex := Ord(cmNextPage);
  F.RemoveKeyButton.Click;
  F.ShortcutList.ItemIndex := Ord(cmSettings);
  F.HotKeyEdit.HotKey := KeyCtrlK;
  F.AddKeyButton.Click;
  AssertEquals(7, FEvents);
  F.ResetAllKeysButton.Click;
  AssertEquals('one change for them all', 8, FEvents);
  AssertEquals('nothing asked', 3, FConfirms);
  for C := Low(TCommand) to High(TCommand) do
    AssertEquals(CommandKey(C), KeysOf(DefaultShortcuts(C)), KeysOf(FLast.Shortcuts[C]));
  AssertEquals('—', F.ShortcutList.Items[Ord(cmSettings)].SubItems[0]);
  AssertEquals(Format('%s、%s、%s', [Shown(VK_NEXT), Shown(VK_RIGHT), Shown(VK_SPACE)]),
    F.ShortcutList.Items[Ord(cmNextPage)].SubItems[0]);
  AssertEquals('the selected command''s keys follow', 0, F.ShortcutKeys.Count);
  AssertFalse(F.ResetAllKeysButton.Enabled);
  F.ResetAllKeysButtonClick(F.ResetAllKeysButton);
  AssertEquals('nothing to reset', 8, FEvents);
end;

{ The dialog's keys reach the main form's actions as they change, and the file when it is
  written; a taken key is asked about through the main form's OnConfirm. }
procedure TSettingsFormTest.ShortcutsAppliedLive;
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
    Main.OnConfirm := @ConfirmAsked;
    Dlg := Main.CreateSettingsDialog;
    AssertEquals(Integer(KeyCtrlF), Integer(Main.actFind.ShortCut));
    Dlg.ShortcutList.ItemIndex := Ord(cmFind);
    Dlg.RemoveKeyButton.Click;   // Ctrl+F, its one key
    Dlg.HotKeyEdit.HotKey := KeyCtrlK;
    Dlg.AddKeyButton.Click;
    AssertEquals('applied at once', Integer(KeyCtrlK), Integer(Main.actFind.ShortCut));
    AssertEquals('Ctrl+K', KeysOf(Main.Settings.Shortcuts[cmFind]));
    AssertEquals('the hint follows', Format(rsHintWithShortcut, [rsHintFind, 'Ctrl+K']),
      Main.ShortcutHint(cmFind));
    Dlg.HotKeyEdit.HotKey := KeyCtrlB;
    FAnswer := False;
    Dlg.AddKeyButton.Click;
    AssertEquals('asked through the main form', 1, FConfirms);
    AssertEquals(Integer(KeyCtrlB), Integer(Main.actAddBookmark.ShortCut));
    Dlg.SaveTimer.OnTimer(Dlg.SaveTimer);
    AssertTrue(LoadSettings(SettingsFileName, Saved) = jlOk);
    AssertEquals('written', 'Ctrl+K', KeysOf(Saved.Shortcuts[cmFind]));
    AssertEquals('Ctrl+B', KeysOf(Saved.Shortcuts[cmAddBookmark]));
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
  TListViewAccess = class(TTyCustomListView);
  TListBoxAccess = class(TTyCustomListBox);
  TScrollBarAccess = class(TTyCustomScrollBar);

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
    else if AControl is TTyCustomListView then
      TListViewAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomListBox then
      TListBoxAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomScrollBar then
      TScrollBarAccess(AControl).RenderTo(ACanvas, R, 96)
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
  PageNames: array[0..5] of string = ('look', 'scheme', 'turning', 'speech', 'keys', 'general');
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
  // the general page with every row in use
  S.ShowTrayIcon := True;
  S.BossKeyEnabled := True;
  S.RestReminder := True;
  S.RestHours := 2;
  Ctrl := TTyStyleController.Create(nil);
  try
    Ctrl.ThemeName := 'default';
    F.Controller := Ctrl;
    Ctrl.Mode := 'light';
    F.LoadVoices(True, ['Microsoft Huihui Desktop - Chinese (Simplified)',
      'Microsoft Zira Desktop - English (United States)']);
    F.LoadFrom(S);
    // the keys page with a command of three keys, a key recorded in the field
    F.ShortcutList.ItemIndex := Ord(cmNextPage);
    F.ShortcutList.ScrollIntoView(Ord(cmNextPage));
    F.HotKeyEdit.HotKey := KeyCtrlK;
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
    ShowPage(5);
    Save('settings-general-dark.png');
    F.Controller := nil;
  finally
    Ctrl.Free;
  end;
  AssertEquals('the global mode is untouched', 'light', TyDefaultController.Mode);
  AssertTrue(FileExists(LookSampleDir + 'settings-keys-light.png'));
  AssertTrue(FileExists(LookSampleDir + 'settings-scheme-dark.png'));
end;

{ The speech page is there only when the platform has an engine; the voice list is the engine's,
  after the default, and can be chosen from only when the engine lets the voice be chosen. }
procedure TSettingsFormTest.SpeechPageFollowsTheEngine;
begin
  F.LoadFrom(DefaultSettings);
  F.LoadVoices(False, []);
  AssertFalse('no engine, no page', F.SpeechPage.TabVisible);
  AssertEquals('the other pages stay', 6, F.Pages.PageCount);
  F.LoadVoices(True, ['Voice A', 'Voice B']);
  AssertTrue(F.SpeechPage.TabVisible);
  AssertEquals(3, F.VoiceCombo.Items.Count);
  AssertEquals(rsVoiceDefault, F.VoiceCombo.Items[0]);
  AssertEquals('Voice A', F.VoiceCombo.Items[1]);
  AssertEquals('Voice B', F.VoiceCombo.Items[2]);
  AssertEquals('the default is chosen', 0, F.VoiceCombo.ItemIndex);
  AssertTrue(F.VoiceCombo.Enabled);
  F.LoadVoices(True, []);
  AssertTrue(F.SpeechPage.TabVisible);
  AssertEquals('the default alone', 1, F.VoiceCombo.Items.Count);
  AssertEquals(0, F.VoiceCombo.ItemIndex);
  AssertFalse('nothing to choose from', F.VoiceCombo.Enabled);
  AssertEquals(0, FEvents);
end;

procedure TSettingsFormTest.SpeechControlsRoundTrip;
var
  S: TReaderSettings;
begin
  AssertEquals(-10, F.RateTrack.Min);
  AssertEquals(10, F.RateTrack.Max);
  AssertEquals(0, F.VolumeTrack.Min);
  AssertEquals(100, F.VolumeTrack.Max);
  F.LoadVoices(True, ['Voice A', 'Voice B']);
  S := DefaultSettings;
  S.SpeechVoice := 'Voice B';
  S.SpeechRate := -3;
  S.SpeechVolume := 60;
  F.LoadFrom(S);
  AssertEquals('Voice B', F.VoiceCombo.Text);
  AssertEquals(-3, F.RateTrack.Position);
  AssertEquals(60, F.VolumeTrack.Position);
  AssertEquals('-3', F.RateValue.Caption);
  AssertEquals('60', F.VolumeValue.Caption);
  AssertEquals(0, FEvents);
  AssertEquals('Voice B', F.Current.SpeechVoice);
  AssertEquals(-3, F.Current.SpeechRate);
  AssertEquals(60, F.Current.SpeechVolume);
  // a voice this machine does not have is kept, as an unknown theme is
  S.SpeechVoice := 'Gone Voice';
  F.LoadFrom(S);
  AssertEquals(-1, F.VoiceCombo.ItemIndex);
  AssertEquals('Gone Voice', F.Current.SpeechVoice);
  F.RateTrack.Position := 2;
  AssertEquals('Gone Voice', FLast.SpeechVoice);
  AssertEquals(2, FLast.SpeechRate);
  AssertEquals('2', F.RateValue.Caption);
  // so is any voice when the engine gives none to choose from
  F.LoadVoices(True, []);
  AssertEquals('Gone Voice', F.Current.SpeechVoice);
  // the default voice is ''
  F.LoadVoices(True, ['Voice A']);
  F.VoiceCombo.ItemIndex := 0;
  AssertEquals('', FLast.SpeechVoice);
end;

procedure TSettingsFormTest.HanConversionRoundTrips;
var
  S: TReaderSettings;
begin
  AssertEquals(3, F.HanCombo.Items.Count);
  AssertEquals(rsCmdConvertNone, F.HanCombo.Items[0]);
  AssertEquals(rsCmdConvertSimplified, F.HanCombo.Items[1]);
  AssertEquals(rsCmdConvertTraditional, F.HanCombo.Items[2]);
  S := DefaultSettings;
  F.LoadFrom(S);
  AssertEquals('none by default', 0, F.HanCombo.ItemIndex);
  S.HanConversion := 'traditional';
  F.LoadFrom(S);
  AssertEquals(2, F.HanCombo.ItemIndex);
  AssertEquals('traditional', F.Current.HanConversion);
  F.HanCombo.ItemIndex := 1;
  AssertEquals(1, FEvents);
  AssertEquals('simplified', FLast.HanConversion);
  F.HanCombo.ItemIndex := 0;
  AssertEquals('none', FLast.HanConversion);
end;

{ Each of the controls Task 7 added reports a change set from code, once. }
procedure TSettingsFormTest.NewControlsFire;
begin
  F.LoadVoices(True, ['Voice A']);
  F.LoadFrom(DefaultSettings);
  F.HanCombo.ItemIndex := 2;       AssertEquals('conversion', 1, FEvents);
  F.VoiceCombo.ItemIndex := 1;     AssertEquals('voice', 2, FEvents);
  AssertEquals('Voice A', FLast.SpeechVoice);
  F.RateTrack.Position := -5;      AssertEquals('rate', 3, FEvents);
  F.VolumeTrack.Position := 20;    AssertEquals('volume', 4, FEvents);
  AssertEquals(-5, FLast.SpeechRate);
  AssertEquals(20, FLast.SpeechVolume);
  F.DefaultsButton.Click;
  AssertEquals('back to the defaults', 'none', FLast.HanConversion);
  AssertEquals('', FLast.SpeechVoice);
  AssertEquals(0, FLast.SpeechRate);
  AssertEquals(100, FLast.SpeechVolume);
  AssertEquals(0, F.VoiceCombo.ItemIndex);
end;

procedure TSettingsFormTest.SampleButtonAsksTheOwner;
begin
  AssertEquals('试听', F.SampleButton.Caption);
  AssertTrue('a handler to ask', Assigned(F.SampleButton.OnClick));
end;

procedure TSettingsFormTest.GeneralPageHasTrayAndBossKey;
begin
  AssertTrue(F.ShowTrayCheck.Parent = F.GeneralPage);
  AssertTrue(F.CloseToTrayCheck.Parent = F.GeneralPage);
  AssertTrue(F.BossKeyCheck.Parent = F.GeneralPage);
  AssertTrue(F.BossKeyEdit.Parent = F.GeneralPage);
  AssertEquals('显示托盘图标', F.ShowTrayCheck.Caption);
  AssertEquals('关闭时最小化到托盘', F.CloseToTrayCheck.Caption);
  AssertEquals('老板键', F.BossKeyCheck.Caption);
  AssertTrue('below the rows before them', F.ShowTrayCheck.Top > F.RestoreCheck.Top);
  AssertTrue(F.CloseToTrayCheck.Top > F.ShowTrayCheck.Top);
  AssertTrue(F.BossKeyCheck.Top > F.CloseToTrayCheck.Top);
  AssertEquals('the key field beside its box', F.BossKeyCheck.Top, F.BossKeyEdit.Top);
  AssertTrue(F.BossKeyEdit.Left >= F.BossKeyCheck.Left + F.BossKeyCheck.Width);
end;

procedure TSettingsFormTest.GeneralPageRoundTrips;
var
  S: TReaderSettings;
begin
  F.LoadFrom(DefaultSettings);
  AssertFalse(F.ShowTrayCheck.Checked);
  AssertFalse(F.CloseToTrayCheck.Checked);
  AssertFalse(F.BossKeyCheck.Checked);
  AssertEquals('the default key', KeyCtrlQ, F.BossKeyEdit.HotKey);
  AssertFalse('the key is for an enabled boss key', F.BossKeyEdit.Enabled);
  S := DefaultSettings;
  S.ShowTrayIcon := True;
  S.CloseToTray := True;
  S.BossKeyEnabled := True;
  S.BossKey := KeyCtrlAltB;
  F.LoadFrom(S);
  AssertEquals('loading fires nothing', 0, FEvents);
  AssertTrue(F.ShowTrayCheck.Checked);
  AssertTrue(F.CloseToTrayCheck.Checked);
  AssertTrue(F.BossKeyCheck.Checked);
  AssertTrue(F.BossKeyEdit.Enabled);
  AssertEquals(KeyCtrlAltB, F.BossKeyEdit.HotKey);
  AssertTrue(F.Current.ShowTrayIcon);
  AssertTrue(F.Current.CloseToTray);
  AssertTrue(F.Current.BossKeyEnabled);
  AssertEquals(KeyCtrlAltB, F.Current.BossKey);
  F.ShowTrayCheck.Checked := False;     AssertEquals('tray icon', 1, FEvents);
  AssertFalse(FLast.ShowTrayIcon);
  F.CloseToTrayCheck.Checked := False;  AssertEquals('close to tray', 2, FEvents);
  AssertFalse(FLast.CloseToTray);
  F.BossKeyEdit.HotKey := KeyCtrlQ;     AssertEquals('boss key', 3, FEvents);
  AssertEquals(KeyCtrlQ, FLast.BossKey);
  F.BossKeyCheck.Checked := False;      AssertEquals('boss key off', 4, FEvents);
  AssertFalse(FLast.BossKeyEnabled);
  AssertFalse(F.BossKeyEdit.Enabled);
  AssertEquals('the key stays', KeyCtrlQ, FLast.BossKey);
  S.BossKey := KeyCtrlAltB;
  F.LoadFrom(S);
  F.DefaultsButton.Click;
  AssertFalse('back to the defaults', FLast.ShowTrayIcon);
  AssertFalse(FLast.CloseToTray);
  AssertFalse(FLast.BossKeyEnabled);
  AssertEquals(KeyCtrlQ, FLast.BossKey);
  AssertEquals(KeyCtrlQ, F.BossKeyEdit.HotKey);
end;

{ The boss key acts in every program, so it never is a key that types (BossKeyAllowed): the
  field puts Ctrl on a key pressed alone or with Shift, and a key it records without Ctrl, Alt
  or Meta all the same (Space, Del and Enter alone, Backspace's "none") gives way to the key
  before. }
procedure TSettingsFormTest.BossKeyNeedsAModifier;
begin
  F.LoadFrom(DefaultSettings);
  AssertTrue('alone or with Shift is not allowed',
    F.BossKeyEdit.InvalidKeys = [hcNone, hcShift]);
  AssertTrue('Ctrl is put on instead', F.BossKeyEdit.Modifiers = [hkCtrl]);
  AssertEquals('Q alone is Ctrl+Q', KeyCtrlQ,
    THotKeyAccess(F.BossKeyEdit).ApplyRules(VK_A + 16, []));
  AssertEquals('Shift+Q is Ctrl+Q', KeyCtrlQ,
    THotKeyAccess(F.BossKeyEdit).ApplyRules(VK_A + 16, [ssShift]));
  AssertEquals('Alt+B stays', scAlt or (VK_A + 1),
    THotKeyAccess(F.BossKeyEdit).ApplyRules(VK_A + 1, [ssAlt]));
  F.BossKeyEdit.HotKey := KeyCtrlAltB;
  AssertEquals(1, FEvents);
  F.BossKeyEdit.HotKey := VK_SPACE;
  AssertEquals('Space alone gives way', KeyCtrlAltB, F.BossKeyEdit.HotKey);
  F.BossKeyEdit.HotKey := 0;
  AssertEquals('so does none', KeyCtrlAltB, F.BossKeyEdit.HotKey);
  F.BossKeyEdit.HotKey := VK_A + 16;
  AssertEquals('and a letter alone', KeyCtrlAltB, F.BossKeyEdit.HotKey);
  F.BossKeyEdit.HotKey := scShift or VK_DELETE;
  AssertEquals('and Shift+Del', KeyCtrlAltB, F.BossKeyEdit.HotKey);
  F.BossKeyEdit.HotKey := scCtrl or (VK_A + 21);
  AssertEquals('and Ctrl+V, an editing chord', KeyCtrlAltB, F.BossKeyEdit.HotKey);
  AssertEquals('none of them is a change', 1, FEvents);
  AssertEquals(KeyCtrlAltB, F.Current.BossKey);
end;

{ Off Windows there is no global key: the boss key's row is hidden, the tray rows stay. }
procedure TSettingsFormTest.BossKeyRowFollowsSupport;
begin
  F.LoadFrom(DefaultSettings);
  AssertTrue('shown until told otherwise', F.BossKeyCheck.Visible);
  F.LoadBossKeySupport(False);
  AssertFalse(F.BossKeyCheck.Visible);
  AssertFalse(F.BossKeyEdit.Visible);
  AssertFalse(F.BossKeyHelp.Visible);
  AssertTrue(F.ShowTrayCheck.Visible);
  AssertTrue(F.CloseToTrayCheck.Visible);
  F.LoadBossKeySupport(True);
  AssertTrue(F.BossKeyCheck.Visible);
  AssertTrue(F.BossKeyEdit.Visible);
  AssertTrue(F.BossKeyHelp.Visible);
  AssertEquals(0, FEvents);
end;

{ Task 9: the rest reminder's box and its hours, under the boss key's rows; the hours are for a
  reminder that is on. }
procedure TSettingsFormTest.GeneralPageHasRestReminder;
var
  S: TReaderSettings;
begin
  AssertTrue(F.RestReminderCheck.Parent = F.GeneralPage);
  AssertTrue(F.RestHoursEdit.Parent = F.GeneralPage);
  AssertEquals('休息提醒', F.RestReminderCheck.Caption);
  AssertTrue('below the boss key''s help',
    F.RestReminderCheck.Top >= F.BossKeyHelp.Top + F.BossKeyHelp.Height);
  AssertEquals('the hours beside the box', F.RestReminderCheck.Top, F.RestHoursEdit.Top);
  AssertTrue(F.RestHoursEdit.Left >= F.RestReminderCheck.Left + F.RestReminderCheck.Width);
  AssertEquals(1, F.RestHoursEdit.MinValue);
  AssertEquals(8, F.RestHoursEdit.MaxValue);
  AssertEquals('every', '每', F.RestHoursLabel.Caption);
  AssertEquals('小时', F.RestHoursUnit.Caption);
  F.LoadFrom(DefaultSettings);
  AssertFalse(F.RestReminderCheck.Checked);
  AssertEquals(1, F.RestHoursEdit.Value);
  AssertFalse('the hours are for a reminder that is on', F.RestHoursEdit.Enabled);
  S := DefaultSettings;
  S.RestReminder := True;
  S.RestHours := 4;
  F.LoadFrom(S);
  AssertEquals('loading fires nothing', 0, FEvents);
  AssertTrue(F.RestReminderCheck.Checked);
  AssertEquals(4, F.RestHoursEdit.Value);
  AssertTrue(F.RestHoursEdit.Enabled);
  AssertTrue(F.Current.RestReminder);
  AssertEquals(4, F.Current.RestHours);
  F.RestHoursEdit.Value := 6;           AssertEquals('hours', 1, FEvents);
  AssertEquals(6, FLast.RestHours);
  F.RestReminderCheck.Checked := False; AssertEquals('reminder off', 2, FEvents);
  AssertFalse(FLast.RestReminder);
  AssertFalse(F.RestHoursEdit.Enabled);
  AssertEquals('the hours stay', 6, FLast.RestHours);
  F.LoadFrom(S);
  F.DefaultsButton.Click;
  AssertFalse('back to the defaults', FLast.RestReminder);
  AssertEquals(1, FLast.RestHours);
  AssertEquals(1, F.RestHoursEdit.Value);
end;

{ Phase 3 Minor 11: the punctuation and keypad keys have names now, so the page records them;
  a global command still needs Ctrl or Alt with them, and never takes an editing chord. }
procedure TSettingsFormTest.PunctuationAndKeypadKeysCanBeAdded;
const
  VK_OEM_COMMA = $BC;
  VK_ADD = $6B;
  KeyCtrlC = scCtrl or (VK_A + 2);
begin
  F.LoadFrom(DefaultSettings);
  F.ShortcutList.ItemIndex := Ord(cmNextPage);
  F.HotKeyEdit.HotKey := VK_OEM_COMMA;
  AssertTrue('the page takes a comma', F.AddKeyButton.Enabled);
  F.AddKeyButton.Click;
  AssertEquals(1, FEvents);
  AssertEquals('PgDn,Right,Space,Comma', KeysOf(FLast.Shortcuts[cmNextPage]));
  F.ShortcutList.ItemIndex := Ord(cmSettings);
  F.HotKeyEdit.HotKey := scCtrl or VK_ADD;
  AssertTrue('Ctrl and the keypad''s plus', F.AddKeyButton.Enabled);
  F.AddKeyButton.Click;
  AssertEquals('Ctrl+NumAdd', KeysOf(FLast.Shortcuts[cmSettings]));
  F.ShortcutList.ItemIndex := Ord(cmFind);
  F.HotKeyEdit.HotKey := VK_OEM_COMMA;
  AssertFalse('a comma alone types', F.AddKeyButton.Enabled);
  F.HotKeyEdit.HotKey := KeyCtrlC;
  AssertFalse('Ctrl+C copies in the find box', F.AddKeyButton.Enabled);
  F.ShortcutList.ItemIndex := Ord(cmNextLine);
  AssertTrue('a reading command may (the copy''s: it would ask)', F.AddKeyButton.Enabled);
end;

{ The boss key is global: a key a command has in effect would be taken from it, so the field gives
  way to the key before and a line under it says why, in the help's place. }
procedure TSettingsFormTest.BossKeyUsedByACommandIsRefused;
begin
  F.LoadFrom(DefaultSettings);
  AssertTrue(F.BossKeyNote.Parent = F.GeneralPage);
  AssertFalse('no note at first', F.BossKeyNote.Visible);
  AssertTrue(F.BossKeyHelp.Visible);
  AssertTrue('under the field', F.BossKeyNote.Top >= F.BossKeyEdit.Top + F.BossKeyEdit.Height);
  AssertTrue('above the rest reminder',
    F.BossKeyNote.Top + F.BossKeyNote.Height <= F.RestReminderCheck.Top);
  F.BossKeyEdit.HotKey := KeyCtrlF;   // find's
  AssertEquals('the key before stays', KeyCtrlQ, F.BossKeyEdit.HotKey);
  AssertEquals('no change', 0, FEvents);
  AssertEquals(KeyCtrlQ, F.Current.BossKey);
  AssertTrue('a line says why', F.BossKeyNote.Visible);
  AssertEquals(Format(rsBossKeyUsedByCommand, [Shown(KeyCtrlF), rsCmdFind]),
    F.BossKeyNote.Caption);
  AssertEquals('Ctrl+F 已经用于“查找”，不能当老板键。', Format(rsBossKeyUsedByCommand,
    ['Ctrl+F', rsCmdFind]));
  AssertFalse('in the help''s place', F.BossKeyHelp.Visible);
  F.BossKeyEdit.HotKey := KeyCtrlAltB;   // no one's
  AssertEquals('taken', 1, FEvents);
  AssertEquals(KeyCtrlAltB, FLast.BossKey);
  AssertFalse('the line goes', F.BossKeyNote.Visible);
  AssertTrue('the help comes back', F.BossKeyHelp.Visible);
  // the keys as the shortcuts page has them: find gives Ctrl+F up, and it is free
  F.ShortcutList.ItemIndex := Ord(cmFind);
  F.ShortcutKeys.ItemIndex := 0;
  F.RemoveKeyButton.Click;
  F.BossKeyEdit.HotKey := KeyCtrlF;
  AssertEquals('free now', KeyCtrlF, F.Current.BossKey);
  AssertFalse(F.BossKeyNote.Visible);
  // loading again, or no global keys, leaves no line
  F.BossKeyEdit.HotKey := KeyCtrlB;   // the bookmark's
  AssertTrue(F.BossKeyNote.Visible);
  F.LoadFrom(DefaultSettings);
  AssertFalse('loaded again', F.BossKeyNote.Visible);
  AssertTrue(F.BossKeyHelp.Visible);
  F.BossKeyEdit.HotKey := KeyCtrlB;
  F.LoadBossKeySupport(False);
  AssertFalse('no row, no line', F.BossKeyNote.Visible);
  AssertFalse(F.BossKeyHelp.Visible);
end;

initialization
  RegisterTest(TSettingsFormTest);

end.
