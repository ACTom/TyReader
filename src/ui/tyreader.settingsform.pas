unit tyreader.settingsform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls,
  tyControls.Types, tyControls.Form, tyControls.PageControl, tyControls.TabSheet,
  tyControls.TyLabel, tyControls.SpinEdit, tyControls.ComboBox, tyControls.CheckBox,
  tyControls.Button, tyControls.ColorButton, tyControls.Panel, tyControls.TrackBar,
  tyControls.ListView, tyControls.ListBox, tyControls.HotKey,
  tyControls.Dialogs.Font, tyControls.Dialogs.FileDialog,
  tyreader.settings, tyreader.commands;

type
  TSettingsChangedEvent = procedure(Sender: TObject; const ASettings: TReaderSettings) of object;
  { A yes-or-no question; True is yes. The main form's and the settings dialog's. }
  TConfirmEvent = function(const AText: string): Boolean of object;

  { The preferences, applied as they are changed: every edit reports the whole record
    through OnSettingsChanged. There is nothing to confirm or cancel. Writing them down is
    asked for through OnSaveSettings once the edits stop for half a second, so a dragged
    slider or a held spin button is one write, and at once when the dialog closes. }
  TSettingsForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    Pages: TTyPageControl;
    LookPage: TTyTabSheet;
    FontLabel: TTyLabel;
    FontButton: TTyButton;
    FontDefaultButton: TTyButton;
    FontSizeLabel: TTyLabel;
    FontSizeEdit: TTySpinEdit;
    FontSizeUnit: TTyLabel;
    LineSpacingLabel: TTyLabel;
    LineSpacingEdit: TTySpinEdit;
    LineSpacingUnit: TTyLabel;
    ParaSpacingLabel: TTyLabel;
    ParaSpacingEdit: TTySpinEdit;
    ParaSpacingUnit: TTyLabel;
    IndentLabel: TTyLabel;
    IndentEdit: TTySpinEdit;
    IndentUnit: TTyLabel;
    LetterSpacingLabel: TTyLabel;
    LetterSpacingEdit: TTySpinEdit;
    LetterSpacingUnit: TTyLabel;
    MarginLeftLabel: TTyLabel;
    MarginLeftEdit: TTySpinEdit;
    MarginLeftUnit: TTyLabel;
    MarginRightLabel: TTyLabel;
    MarginRightEdit: TTySpinEdit;
    MarginRightUnit: TTyLabel;
    MarginTopLabel: TTyLabel;
    MarginTopEdit: TTySpinEdit;
    MarginTopUnit: TTyLabel;
    MarginBottomLabel: TTyLabel;
    MarginBottomEdit: TTySpinEdit;
    MarginBottomUnit: TTyLabel;
    HanLabel: TTyLabel;
    HanCombo: TTyComboBox;
    SchemePage: TTyTabSheet;
    SchemeLabel: TTyLabel;
    SchemeCombo: TTyComboBox;
    BackColorLabel: TTyLabel;
    BackColorButton: TTyColorButton;
    TextColorLabel: TTyLabel;
    TextColorButton: TTyColorButton;
    ImageLabel: TTyLabel;
    ImageButton: TTyButton;
    ImageClearButton: TTyButton;
    ImagePathLabel: TTyLabel;
    ImageModeLabel: TTyLabel;
    ImageModeCombo: TTyComboBox;
    PreviewLabel: TTyLabel;
    Preview: TTyPanel;
    TurningPage: TTyTabSheet;
    WheelLinesLabel: TTyLabel;
    WheelLinesEdit: TTySpinEdit;
    WheelLinesUnit: TTyLabel;
    ClickToTurnCheck: TTyCheckBox;
    ScrollBarLabel: TTyLabel;
    ScrollBarCombo: TTyComboBox;
    AutoModeLabel: TTyLabel;
    AutoModeCombo: TTyComboBox;
    AutoLineLabel: TTyLabel;
    AutoLineEdit: TTySpinEdit;
    AutoLineUnit: TTyLabel;
    AutoPageLabel: TTyLabel;
    AutoPageEdit: TTySpinEdit;
    AutoPageUnit: TTyLabel;
    AutoSpeedLabel: TTyLabel;
    AutoSpeedTrack: TTyTrackBar;
    AutoSpeedValue: TTyLabel;
    SpeechPage: TTyTabSheet;
    VoiceLabel: TTyLabel;
    VoiceCombo: TTyComboBox;
    RateLabel: TTyLabel;
    RateTrack: TTyTrackBar;
    RateValue: TTyLabel;
    VolumeLabel: TTyLabel;
    VolumeTrack: TTyTrackBar;
    VolumeValue: TTyLabel;
    SampleButton: TTyButton;
    ShortcutsPage: TTyTabSheet;
    ShortcutList: TTyListView;
    ShortcutKeys: TTyListBox;
    HotKeyEdit: TTyHotKey;
    AddKeyButton: TTyButton;
    RemoveKeyButton: TTyButton;
    ResetCommandButton: TTyButton;
    ResetAllKeysButton: TTyButton;
    ShortcutHelp: TTyLabel;
    GeneralPage: TTyTabSheet;
    ThemeLabel: TTyLabel;
    ThemeCombo: TTyComboBox;
    ModeLabel: TTyLabel;
    ModeCombo: TTyComboBox;
    RestoreCheck: TTyCheckBox;
    ShowTrayCheck: TTyCheckBox;
    CloseToTrayCheck: TTyCheckBox;
    BossKeyCheck: TTyCheckBox;
    BossKeyEdit: TTyHotKey;
    BossKeyHelp: TTyLabel;
    BossKeyNote: TTyLabel;
    RestReminderCheck: TTyCheckBox;
    RestHoursLabel: TTyLabel;
    RestHoursEdit: TTySpinEdit;
    RestHoursUnit: TTyLabel;
    DefaultsButton: TTyButton;
    CloseButton: TTyButton;
    FontDlg: TTyFontDialog;
    PictureDlg: TTyOpenPictureDialog;
    SaveTimer: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure ControlChanged(Sender: TObject);
    procedure FontButtonClick(Sender: TObject);
    procedure FontDefaultButtonClick(Sender: TObject);
    procedure ImageButtonClick(Sender: TObject);
    procedure ImageClearButtonClick(Sender: TObject);
    procedure DefaultsButtonClick(Sender: TObject);
    procedure SaveTimerTimer(Sender: TObject);
    procedure ShortcutListSelectItem(Sender: TObject; AIndex: Integer; ASelected: Boolean);
    procedure ShortcutKeysSelectionChange(Sender: TObject; AUser: Boolean);
    procedure HotKeyEditChange(Sender: TObject);
    procedure AddKeyButtonClick(Sender: TObject);
    procedure RemoveKeyButtonClick(Sender: TObject);
    procedure ResetCommandButtonClick(Sender: TObject);
    procedure ResetAllKeysButtonClick(Sender: TObject);
    procedure SampleButtonClick(Sender: TObject);
    procedure BossKeyEditChange(Sender: TObject);
  private
    FBase: TReaderSettings;      // what LoadFrom was given; the controls are laid over it
    FFontName: string;
    FPicture: string;            // the background picture; '' none
    { The shortcuts page's keys: each key on one command at most (EffectiveShortcuts), as the
      main form puts them in effect. ShortcutList's row N is TCommand(N). }
    FKeys: TShortcutMap;
    FLoading: Boolean;
    FOnSettingsChanged: TSettingsChangedEvent;
    FOnSaveSettings: TNotifyEvent;
    FOnConfirm: TConfirmEvent;
    FVoices: TStringArray;       // the engine's voices: VoiceCombo's rows after the default
    FOnSpeakSample: TNotifyEvent;
    FBossKey: Word;              // the boss key the controls say: BossKeyEdit's last allowed key
    FBossKeySupported: Boolean;  // LoadBossKeySupport's: the row shows
    { The line under the boss key's field: AText in the help's place; '' the help again. }
    procedure ShowBossKeyNote(const AText: string);
    procedure ShowFontName;
    { VoiceCombo's row for AVoice: the default for '' or when there are no voices to choose
      from; none for a voice the engine does not have. Enabled only with voices. }
    procedure ShowVoice(const AVoice: string);
    { The voice the controls say: '' the default; the loaded one when VoiceCombo has no row
      selected or no voices to choose from. }
    function ChosenVoice: string;
    procedure ShowPicture;
    { What follows other controls: the custom colour controls are for 'custom' only, the
      speed control is the chosen mode's, the preview wears the scheme. }
    procedure UpdateDependents;
    function PreviewStyle: string;
    { The controls' values in the fields CopyEditedFields copies; the others are empty. }
    function ControlValues: TReaderSettings;
    procedure Changed;
    function Confirm(const AText: string): Boolean;
    { The command of ShortcutList's selected row; False when none is selected. }
    function SelectedCommand(out ACommand: TCommand): Boolean;
    { The list's key column from FKeys, then the selected command's keys (ShowCommandKeys). }
    procedure ShowShortcuts(AKeyRow: Integer);
    { ShortcutKeys: the selected command's keys, one a row, row AKeyRow selected (the last one
      when there are fewer; -1 none); then the buttons. }
    procedure ShowCommandKeys(AKeyRow: Integer);
    { The page's buttons enabled for what they would do now. }
    procedure UpdateKeyButtons;
    { AKey free for ACommand: True when no other command has it, or the one that has it gave
      it up -- asked first, as every key given to a command is. }
    function FreeKeyFor(ACommand: TCommand; AKey: Word): Boolean;
    { FKeys changed: shown with row AKeyRow of ShortcutKeys selected, and reported. }
    procedure KeysChanged(AKeyRow: Integer);
  public
    procedure LoadFrom(const ASettings: TReaderSettings);   // fills the controls; fires nothing
    function Current: TReaderSettings;                      // what the controls say now
    { What the font dialog's OK does: AName is the family, '' the default reading font. }
    procedure UseFont(const AName: string);
    { What the picture dialog's OK does; '' is no picture. }
    procedure UsePicture(const APath: string);
    property OnSettingsChanged: TSettingsChangedEvent read FOnSettingsChanged write FOnSettingsChanged;
    { The settings reported so far are to be written: 500 ms after the last change, or when
      the dialog closes with a change not yet written. }
    property OnSaveSettings: TNotifyEvent read FOnSaveSettings write FOnSaveSettings;
    { Asked before a key another command has is given to the selected one; nil asks with a
      dialog. The main form passes its own; tests set it so that no dialog shows. }
    property OnConfirm: TConfirmEvent read FOnConfirm write FOnConfirm;
    { The speech page: hidden without an engine (AAvailable False); else its voice list is
      the default and then AVoices, the engine's, and can be chosen from only when AVoices has
      some. The voice the controls say stays chosen. Fires nothing. }
    procedure LoadVoices(AAvailable: Boolean; const AVoices: array of string);
    { 试听: the owner speaks a sentence with the settings reported so far. }
    property OnSpeakSample: TNotifyEvent read FOnSpeakSample write FOnSpeakSample;
    { The general page's boss key row: hidden where the platform has no global keys
      (ASupported False); shown until this says otherwise. Fires nothing. }
    procedure LoadBossKeySupport(ASupported: Boolean);
  end;

{ The one list of the fields the dialog edits: copies them from ASrc into ADest and leaves
  every other field (where the window was, the sidebar) as ADest has it. Current lays the
  controls over the loaded record with it; the defaults button resets with it. }
procedure CopyEditedFields(var ADest: TReaderSettings; const ASrc: TReaderSettings);

implementation

uses
  Dialogs, tyControls.BuiltinThemes, tyControls.Dialogs,
  tyreader.hanconv, tyreader.strings;

{$R *.lfm}

const
  // the rows of the combo boxes, in order
  ModeNames: array[0..1] of string = ('light', 'dark');
  SchemeNames: array[0..4] of string = ('theme', 'paper', 'green', 'night', 'custom');
  PictureModeNames: array[0..2] of string = ('center', 'stretch', 'tile');
  ScrollBarNames: array[0..2] of string = ('hidden', 'auto', 'always');
  AutoTurnNames: array[0..2] of string = ('line', 'page', 'scroll');
  CustomScheme = 4;
  TurnByLine = 0;
  TurnByPage = 1;
  TurnByScroll = 2;
  LclDefaultFontName = 'default';

procedure CopyEditedFields(var ADest: TReaderSettings; const ASrc: TReaderSettings);
begin
  ADest.ThemeName := ASrc.ThemeName;
  ADest.ThemeMode := ASrc.ThemeMode;
  ADest.FontName := ASrc.FontName;
  ADest.FontSize := ASrc.FontSize;
  ADest.LineSpacingPct := ASrc.LineSpacingPct;
  ADest.ParaSpacing := ASrc.ParaSpacing;
  ADest.IndentChars := ASrc.IndentChars;
  ADest.LetterSpacing := ASrc.LetterSpacing;
  ADest.MarginLeft := ASrc.MarginLeft;
  ADest.MarginRight := ASrc.MarginRight;
  ADest.MarginTop := ASrc.MarginTop;
  ADest.MarginBottom := ASrc.MarginBottom;
  ADest.WheelLines := ASrc.WheelLines;
  ADest.ScrollBarMode := ASrc.ScrollBarMode;
  ADest.ReadingScheme := ASrc.ReadingScheme;
  ADest.SchemeBackColor := ASrc.SchemeBackColor;
  ADest.SchemeTextColor := ASrc.SchemeTextColor;
  ADest.BackgroundImage := ASrc.BackgroundImage;
  ADest.BackgroundMode := ASrc.BackgroundMode;
  ADest.ClickToTurn := ASrc.ClickToTurn;
  ADest.AutoTurnMode := ASrc.AutoTurnMode;
  ADest.AutoLineSeconds := ASrc.AutoLineSeconds;
  ADest.AutoPageSeconds := ASrc.AutoPageSeconds;
  ADest.AutoScrollSpeed := ASrc.AutoScrollSpeed;
  ADest.Shortcuts := ASrc.Shortcuts;
  ADest.RestoreLastBook := ASrc.RestoreLastBook;
  ADest.HanConversion := ASrc.HanConversion;
  ADest.SpeechVoice := ASrc.SpeechVoice;
  ADest.SpeechRate := ASrc.SpeechRate;
  ADest.SpeechVolume := ASrc.SpeechVolume;
  ADest.ShowTrayIcon := ASrc.ShowTrayIcon;
  ADest.CloseToTray := ASrc.CloseToTray;
  ADest.BossKeyEnabled := ASrc.BossKeyEnabled;
  ADest.BossKey := ASrc.BossKey;
  ADest.RestReminder := ASrc.RestReminder;
  ADest.RestHours := ASrc.RestHours;
end;

{ The row whose text is exactly AName, -1 when there is none. }
function ExactIndex(AItems: TStrings; const AName: string): Integer;
begin
  for Result := 0 to AItems.Count - 1 do
    if AItems[Result] = AName then
      Exit;
  Result := -1;
end;

function IndexOfName(const ANames: array of string; const AName: string): Integer;
begin
  for Result := 0 to High(ANames) do
    if ANames[Result] = AName then
      Exit;
  Result := -1;
end;

{ ANames[AIndex]; AOther when no row is selected. }
function NameAt(const ANames: array of string; AIndex: Integer; const AOther: string): string;
begin
  if (AIndex >= 0) and (AIndex <= High(ANames)) then
    Result := ANames[AIndex]
  else
    Result := AOther;
end;

{ '#RRGGBB', as the settings keep a colour, opaque. }
function HexColor(const AHex: string): TTyColor;
begin
  Result := TTyColor($FF000000 or Cardinal(StrToIntDef('$' + Copy(AHex, 2, 6), 0)));
end;

{ A command's keys as the list shows them: as the key field shows each, rsShortcutSeparator
  between; rsShortcutNone when there are none. }
function KeysText(const AKeys: TShortcuts): string;
var
  I: Integer;
begin
  if Length(AKeys) = 0 then
    Exit(rsShortcutNone);
  Result := '';
  for I := 0 to High(AKeys) do
  begin
    if I > 0 then
      Result := Result + rsShortcutSeparator;
    Result := Result + TTyHotKey.ShortCutText(AKeys[I]);
  end;
end;

function KeyIndex(const AKeys: TShortcuts; AKey: Word): Integer;
begin
  for Result := 0 to High(AKeys) do
    if AKeys[Result] = AKey then
      Exit;
  Result := -1;
end;

{ New arrays, so that a list shared with a record handed out (OnSettingsChanged, Current)
  is never written to. }
function WithKey(const AKeys: TShortcuts; AKey: Word): TShortcuts;
begin
  Result := Copy(AKeys);
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := AKey;
end;

function WithoutKey(const AKeys: TShortcuts; AKey: Word): TShortcuts;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AKeys));
  N := 0;
  for I := 0 to High(AKeys) do
    if AKeys[I] <> AKey then
    begin
      Result[N] := AKeys[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ A key the page gives ACommand: one the settings file can write down (ShortcutToText names
  it; another would be gone after a restart); not Esc, Enter, Tab or Backspace alone, which
  the dialog and the key field keep for themselves; and one ShortcutAllowedFor allows it, so a
  command that works everywhere gets no key that types in the find box or a field. The help
  line (rsShortcutHelp) says both. }
function KeyAllowed(ACommand: TCommand; AKey: Word): Boolean;
begin
  case AKey of
    0, VK_ESCAPE, VK_RETURN, VK_TAB, VK_BACK:
      Result := False;
  else
    Result := (ShortcutToText(AKey) <> '') and ShortcutAllowedFor(ACommand, AKey);
  end;
end;

{ TSettingsForm }

procedure TSettingsForm.FormCreate(Sender: TObject);
var
  ThemeName: string;
  C: TCommand;
  Item: TTyListItem;
begin
  for ThemeName in TyBuiltinThemeNames do
    ThemeCombo.Items.Add(ThemeName);
  ShortcutList.BeginUpdate;
  try
    for C := Low(TCommand) to High(TCommand) do
    begin
      Item := ShortcutList.Items.Add;
      Item.Caption := CommandName(C);
      Item.SubItems.Add('');   // the keys: ShowShortcuts
    end;
  finally
    ShortcutList.EndUpdate;
  end;
  ShortcutList.ItemIndex := 0;
  ShortcutHelp.Caption := rsShortcutHelp;
  SchemeCombo.Items.Add(rsSchemeTheme);
  SchemeCombo.Items.Add(rsSchemePaper);
  SchemeCombo.Items.Add(rsSchemeGreen);
  SchemeCombo.Items.Add(rsSchemeNight);
  SchemeCombo.Items.Add(rsSchemeCustom);
  ImageModeCombo.Items.Add(rsPictureCenter);
  ImageModeCombo.Items.Add(rsPictureStretch);
  ImageModeCombo.Items.Add(rsPictureTile);
  ScrollBarCombo.Items.Add(rsScrollBarHidden);
  ScrollBarCombo.Items.Add(rsScrollBarAuto);
  ScrollBarCombo.Items.Add(rsScrollBarAlways);
  AutoModeCombo.Items.Add(rsAutoTurnLine);
  AutoModeCombo.Items.Add(rsAutoTurnPage);
  AutoModeCombo.Items.Add(rsAutoTurnScroll);
  // THanConversion's order
  HanCombo.Items.Add(rsCmdConvertNone);
  HanCombo.Items.Add(rsCmdConvertSimplified);
  HanCombo.Items.Add(rsCmdConvertTraditional);
  VoiceCombo.Items.Add(rsVoiceDefault);   // the voices come with LoadVoices
  FBossKeySupported := True;   // until LoadBossKeySupport says otherwise
  Preview.Caption := rsSchemeSample;
  PictureDlg.Title := rsPictureDialogTitle;
  LoadFrom(DefaultSettings);
end;

{ A number still being typed is committed by leaving the field; closing the dialog leaves
  it too. A change not yet written is written now. }
procedure TSettingsForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if ActiveControl is TTySpinEdit then
    ActiveControl.EditingDone;
  if SaveTimer.Enabled then
    SaveTimerTimer(SaveTimer);
end;

procedure TSettingsForm.LoadFrom(const ASettings: TReaderSettings);
begin
  FLoading := True;
  try
    FBase := ASettings;
    FFontName := ASettings.FontName;
    ShowFontName;
    FontSizeEdit.Value := ASettings.FontSize;
    LineSpacingEdit.Value := ASettings.LineSpacingPct;
    ParaSpacingEdit.Value := ASettings.ParaSpacing;
    IndentEdit.Value := ASettings.IndentChars;
    LetterSpacingEdit.Value := ASettings.LetterSpacing;
    MarginLeftEdit.Value := ASettings.MarginLeft;
    MarginRightEdit.Value := ASettings.MarginRight;
    MarginTopEdit.Value := ASettings.MarginTop;
    MarginBottomEdit.Value := ASettings.MarginBottom;
    HanCombo.ItemIndex := Ord(HanConversionFromKey(ASettings.HanConversion));
    SchemeCombo.ItemIndex := IndexOfName(SchemeNames, ASettings.ReadingScheme);
    BackColorButton.SelectedColor := HexColor(ASettings.SchemeBackColor);
    TextColorButton.SelectedColor := HexColor(ASettings.SchemeTextColor);
    FPicture := ASettings.BackgroundImage;
    ShowPicture;
    ImageModeCombo.ItemIndex := IndexOfName(PictureModeNames, ASettings.BackgroundMode);
    WheelLinesEdit.Value := ASettings.WheelLines;
    ClickToTurnCheck.Checked := ASettings.ClickToTurn;
    ScrollBarCombo.ItemIndex := IndexOfName(ScrollBarNames, ASettings.ScrollBarMode);
    AutoModeCombo.ItemIndex := IndexOfName(AutoTurnNames, ASettings.AutoTurnMode);
    AutoLineEdit.Value := ASettings.AutoLineSeconds;
    AutoPageEdit.Value := ASettings.AutoPageSeconds;
    AutoSpeedTrack.Position := ASettings.AutoScrollSpeed;
    // an unknown theme selects nothing, and Current hands the stored name back
    ThemeCombo.ItemIndex := ExactIndex(ThemeCombo.Items, ASettings.ThemeName);
    if ASettings.ThemeMode = ModeNames[1] then
      ModeCombo.ItemIndex := 1
    else
      ModeCombo.ItemIndex := 0;
    RestoreCheck.Checked := ASettings.RestoreLastBook;
    ShowTrayCheck.Checked := ASettings.ShowTrayIcon;
    CloseToTrayCheck.Checked := ASettings.CloseToTray;
    BossKeyCheck.Checked := ASettings.BossKeyEnabled;
    FBossKey := ASettings.BossKey;
    BossKeyEdit.HotKey := FBossKey;
    ShowBossKeyNote('');
    RestReminderCheck.Checked := ASettings.RestReminder;
    RestHoursEdit.Value := ASettings.RestHours;
    ShowVoice(ASettings.SpeechVoice);
    RateTrack.Position := ASettings.SpeechRate;
    VolumeTrack.Position := ASettings.SpeechVolume;
    FKeys := EffectiveShortcuts(ASettings.Shortcuts);
    ShowShortcuts(0);
    UpdateDependents;
  finally
    FLoading := False;
  end;
end;

{ A combo box with no row selected (a value the dialog does not offer) hands the loaded
  value back. }
function TSettingsForm.ControlValues: TReaderSettings;
begin
  Result := Default(TReaderSettings);
  if ThemeCombo.ItemIndex >= 0 then
    Result.ThemeName := ThemeCombo.Items[ThemeCombo.ItemIndex]
  else
    Result.ThemeName := FBase.ThemeName;
  Result.ThemeMode := NameAt(ModeNames, ModeCombo.ItemIndex, FBase.ThemeMode);
  Result.FontName := FFontName;
  Result.FontSize := FontSizeEdit.Value;
  Result.LineSpacingPct := LineSpacingEdit.Value;
  Result.ParaSpacing := ParaSpacingEdit.Value;
  Result.IndentChars := IndentEdit.Value;
  Result.LetterSpacing := LetterSpacingEdit.Value;
  Result.MarginLeft := MarginLeftEdit.Value;
  Result.MarginRight := MarginRightEdit.Value;
  Result.MarginTop := MarginTopEdit.Value;
  Result.MarginBottom := MarginBottomEdit.Value;
  Result.WheelLines := WheelLinesEdit.Value;
  Result.ScrollBarMode := NameAt(ScrollBarNames, ScrollBarCombo.ItemIndex, FBase.ScrollBarMode);
  Result.ReadingScheme := NameAt(SchemeNames, SchemeCombo.ItemIndex, FBase.ReadingScheme);
  Result.SchemeBackColor := TyColorHex(BackColorButton.SelectedColor);
  Result.SchemeTextColor := TyColorHex(TextColorButton.SelectedColor);
  Result.BackgroundImage := FPicture;
  Result.BackgroundMode := NameAt(PictureModeNames, ImageModeCombo.ItemIndex,
    FBase.BackgroundMode);
  Result.ClickToTurn := ClickToTurnCheck.Checked;
  Result.AutoTurnMode := NameAt(AutoTurnNames, AutoModeCombo.ItemIndex, FBase.AutoTurnMode);
  Result.AutoLineSeconds := AutoLineEdit.Value;
  Result.AutoPageSeconds := AutoPageEdit.Value;
  Result.AutoScrollSpeed := AutoSpeedTrack.Position;
  Result.Shortcuts := FKeys;
  Result.RestoreLastBook := RestoreCheck.Checked;
  if (HanCombo.ItemIndex >= Ord(Low(THanConversion)))
    and (HanCombo.ItemIndex <= Ord(High(THanConversion))) then
    Result.HanConversion := HanConversionKey(THanConversion(HanCombo.ItemIndex))
  else
    Result.HanConversion := FBase.HanConversion;
  Result.SpeechVoice := ChosenVoice;
  Result.SpeechRate := RateTrack.Position;
  Result.SpeechVolume := VolumeTrack.Position;
  Result.ShowTrayIcon := ShowTrayCheck.Checked;
  Result.CloseToTray := CloseToTrayCheck.Checked;
  Result.BossKeyEnabled := BossKeyCheck.Checked;
  Result.BossKey := FBossKey;
  Result.RestReminder := RestReminderCheck.Checked;
  Result.RestHours := RestHoursEdit.Value;
end;

function TSettingsForm.Current: TReaderSettings;
begin
  Result := FBase;
  CopyEditedFields(Result, ControlValues);
end;

procedure TSettingsForm.UseFont(const AName: string);
begin
  FFontName := AName;
  ShowFontName;
  Changed;
end;

procedure TSettingsForm.UsePicture(const APath: string);
begin
  FPicture := APath;
  ShowPicture;
  Changed;
end;

procedure TSettingsForm.ShowFontName;
begin
  if FFontName = '' then
    FontButton.Caption := rsDefaultFont
  else
    FontButton.Caption := FFontName;
  FontDefaultButton.Enabled := FFontName <> '';
end;

procedure TSettingsForm.ShowPicture;
begin
  if FPicture = '' then
    ImagePathLabel.Caption := rsNoPicture
  else
    ImagePathLabel.Caption := FPicture;
  // the label cuts a long path in the middle; the hint has all of it
  ImagePathLabel.Hint := FPicture;
end;

procedure TSettingsForm.UpdateDependents;
var
  Custom, Line, Page, Scroll: Boolean;
begin
  Custom := SchemeCombo.ItemIndex = CustomScheme;
  BackColorLabel.Enabled := Custom;
  BackColorButton.Enabled := Custom;
  TextColorLabel.Enabled := Custom;
  TextColorButton.Enabled := Custom;
  ImageLabel.Enabled := Custom;
  ImageButton.Enabled := Custom;
  ImageClearButton.Enabled := Custom and (FPicture <> '');
  ImagePathLabel.Enabled := Custom;
  ImageModeLabel.Enabled := Custom;
  ImageModeCombo.Enabled := Custom;
  Preview.StyleOverride := PreviewStyle;

  Line := AutoModeCombo.ItemIndex = TurnByLine;
  Page := AutoModeCombo.ItemIndex = TurnByPage;
  Scroll := AutoModeCombo.ItemIndex = TurnByScroll;
  AutoLineLabel.Enabled := Line;
  AutoLineEdit.Enabled := Line;
  AutoLineUnit.Enabled := Line;
  AutoPageLabel.Enabled := Page;
  AutoPageEdit.Enabled := Page;
  AutoPageUnit.Enabled := Page;
  AutoSpeedLabel.Enabled := Scroll;
  AutoSpeedTrack.Enabled := Scroll;
  AutoSpeedValue.Enabled := Scroll;
  AutoSpeedValue.Caption := Format(rsScrollSpeed, [AutoSpeedTrack.Position]);
  RateValue.Caption := IntToStr(RateTrack.Position);
  VolumeValue.Caption := IntToStr(VolumeTrack.Position);
  BossKeyEdit.Enabled := BossKeyCheck.Checked;
  RestHoursLabel.Enabled := RestReminderCheck.Checked;
  RestHoursEdit.Enabled := RestReminderCheck.Checked;
  RestHoursUnit.Enabled := RestReminderCheck.Checked;
end;

{ The page's colours under the chosen scheme; the theme's own reading page under 'theme'. }
function TSettingsForm.PreviewStyle: string;
var
  Back, Ink: Cardinal;
begin
  if SchemeCombo.ItemIndex = CustomScheme then
    Result := Format('background: %s; color: %s;', [TyColorHex(BackColorButton.SelectedColor),
      TyColorHex(TextColorButton.SelectedColor)])
  else if SchemeColors(NameAt(SchemeNames, SchemeCombo.ItemIndex, ''), Back, Ink) then
    Result := Format('background: %s; color: %s;', [TyColorHex(TTyColor(Back)),
      TyColorHex(TTyColor(Ink))])
  else
    Result := 'background: var(--input-bg);';
end;

procedure TSettingsForm.Changed;
begin
  UpdateDependents;
  if Assigned(FOnSettingsChanged) then
    FOnSettingsChanged(Self, Current);
  // the wait starts again with every change
  SaveTimer.Enabled := False;
  SaveTimer.Enabled := True;
end;

{ Shared by every field: the spin edits' OnValueChange (a committed number), the combo
  boxes' and check boxes' OnChange, the colour buttons' OnColorChange, the track bar's
  OnChange. Each of them also fires when code sets it. }
procedure TSettingsForm.ControlChanged(Sender: TObject);
begin
  // the form file can set a value before its siblings exist; LoadFrom fills quietly
  if FLoading or (csLoading in ComponentState) then
    Exit;
  Changed;
end;

procedure TSettingsForm.FontButtonClick(Sender: TObject);
begin
  if FFontName = '' then
    FontDlg.Font.Name := LclDefaultFontName
  else
    FontDlg.Font.Name := FFontName;
  FontDlg.Font.Size := FontSizeEdit.Value;
  if not FontDlg.Execute then
    Exit;
  // only the family is taken: the size has its own field
  if SameText(FontDlg.Font.Name, LclDefaultFontName) then
    UseFont('')
  else
    UseFont(FontDlg.Font.Name);
end;

procedure TSettingsForm.FontDefaultButtonClick(Sender: TObject);
begin
  UseFont('');
end;

procedure TSettingsForm.ImageButtonClick(Sender: TObject);
begin
  if FPicture <> '' then
  begin
    PictureDlg.InitialDir := ExtractFileDir(FPicture);
    PictureDlg.FileName := ExtractFileName(FPicture);
  end;
  if PictureDlg.Execute then
    UsePicture(PictureDlg.FileName);
end;

procedure TSettingsForm.ImageClearButtonClick(Sender: TObject);
begin
  UsePicture('');
end;

{ Every field the dialog edits back to its default; the rest (where the window was, the
  sidebar) the user cannot see here, so they are kept. }
procedure TSettingsForm.DefaultsButtonClick(Sender: TObject);
var
  S: TReaderSettings;
begin
  S := FBase;
  CopyEditedFields(S, DefaultSettings);
  LoadFrom(S);
  Changed;
end;

procedure TSettingsForm.SaveTimerTimer(Sender: TObject);
begin
  SaveTimer.Enabled := False;
  if Assigned(FOnSaveSettings) then
    FOnSaveSettings(Self);
end;

{ --- the speech page --- }

procedure TSettingsForm.LoadVoices(AAvailable: Boolean; const AVoices: array of string);
var
  Voice: string;
  WasLoading: Boolean;
  I: Integer;
begin
  Voice := ChosenVoice;   // in the old rows
  SpeechPage.TabVisible := AAvailable;
  SetLength(FVoices, Length(AVoices));
  for I := 0 to High(AVoices) do
    FVoices[I] := AVoices[I];
  WasLoading := FLoading;
  FLoading := True;
  try
    VoiceCombo.Items.BeginUpdate;
    try
      VoiceCombo.Items.Clear;
      VoiceCombo.Items.Add(rsVoiceDefault);
      for I := 0 to High(FVoices) do
        VoiceCombo.Items.Add(FVoices[I]);
    finally
      VoiceCombo.Items.EndUpdate;
    end;
    ShowVoice(Voice);
  finally
    FLoading := WasLoading;
  end;
end;

procedure TSettingsForm.ShowVoice(const AVoice: string);
var
  I: Integer;
begin
  I := IndexOfName(FVoices, AVoice);
  if (AVoice = '') or (Length(FVoices) = 0) then
    VoiceCombo.ItemIndex := 0
  else if I >= 0 then
    VoiceCombo.ItemIndex := I + 1
  else
    VoiceCombo.ItemIndex := -1;   // ChosenVoice hands the loaded name back
  VoiceCombo.Enabled := Length(FVoices) > 0;
end;

function TSettingsForm.ChosenVoice: string;
begin
  if (Length(FVoices) = 0) or (VoiceCombo.ItemIndex < 0)
    or (VoiceCombo.ItemIndex > Length(FVoices)) then
    Result := FBase.SpeechVoice
  else if VoiceCombo.ItemIndex = 0 then
    Result := ''
  else
    Result := FVoices[VoiceCombo.ItemIndex - 1];
end;

procedure TSettingsForm.SampleButtonClick(Sender: TObject);
begin
  if Assigned(FOnSpeakSample) then
    FOnSpeakSample(Self);
end;

{ --- the general page --- }

procedure TSettingsForm.LoadBossKeySupport(ASupported: Boolean);
begin
  FBossKeySupported := ASupported;
  BossKeyCheck.Visible := ASupported;
  BossKeyEdit.Visible := ASupported;
  ShowBossKeyNote('');
end;

procedure TSettingsForm.ShowBossKeyNote(const AText: string);
begin
  BossKeyNote.Caption := AText;
  BossKeyNote.Visible := FBossKeySupported and (AText <> '');
  BossKeyHelp.Visible := FBossKeySupported and (AText = '');
end;

{ The field puts Ctrl on a key pressed alone or with Shift (its InvalidKeys and Modifiers); one
  it records without Ctrl, Alt or Meta all the same -- Space, Del or Enter alone, none at all
  (Backspace) -- would type in other programs, and gives way to the key before; so does an
  editing chord (Ctrl+V, Ctrl+Z ...), which would edit there (BossKeyAllowed). So does a key a
  command has on the shortcuts page (FKeys, the keys in effect): the global key would take it
  from the command; the line under the field says so. }
procedure TSettingsForm.BossKeyEditChange(Sender: TObject);
var
  Key: Word;
  Holder: TCommand;
begin
  if FLoading or (csLoading in ComponentState) then
    Exit;
  Key := BossKeyEdit.HotKey;
  if not BossKeyAllowed(Key) then
  begin
    BossKeyEdit.HotKey := FBossKey;   // comes back here with nothing changed
    Exit;
  end;
  if Key = FBossKey then
    Exit;
  if FindShortcutOwner(FKeys, Key, Holder) then
  begin
    ShowBossKeyNote(Format(rsBossKeyUsedByCommand, [TTyHotKey.ShortCutText(Key),
      CommandName(Holder)]));
    BossKeyEdit.HotKey := FBossKey;   // comes back here with nothing changed
    Exit;
  end;
  ShowBossKeyNote('');
  FBossKey := Key;
  Changed;
end;

{ --- the shortcuts page --- }

function TSettingsForm.Confirm(const AText: string): Boolean;
begin
  if Assigned(FOnConfirm) then
    Result := FOnConfirm(AText)
  else
    // "No" is the default: a stray Enter must not take a key from another command
    Result := TyMessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes;
end;

function TSettingsForm.SelectedCommand(out ACommand: TCommand): Boolean;
var
  Row: Integer;
begin
  Row := ShortcutList.ItemIndex;
  Result := (Row >= Ord(Low(TCommand))) and (Row <= Ord(High(TCommand)));
  if Result then
    ACommand := TCommand(Row)
  else
    ACommand := Low(TCommand);
end;

procedure TSettingsForm.ShowShortcuts(AKeyRow: Integer);
var
  C: TCommand;
begin
  ShortcutList.BeginUpdate;
  try
    for C := Low(TCommand) to High(TCommand) do
      ShortcutList.Items[Ord(C)].SubItems[0] := KeysText(FKeys[C]);
  finally
    ShortcutList.EndUpdate;
  end;
  ShowCommandKeys(AKeyRow);
end;

procedure TSettingsForm.ShowCommandKeys(AKeyRow: Integer);
var
  C: TCommand;
  I: Integer;
begin
  ShortcutKeys.Items.BeginUpdate;
  try
    ShortcutKeys.Items.Clear;
    if SelectedCommand(C) then
      for I := 0 to High(FKeys[C]) do
        ShortcutKeys.Items.Add(TTyHotKey.ShortCutText(FKeys[C][I]));
  finally
    ShortcutKeys.Items.EndUpdate;
  end;
  if AKeyRow >= ShortcutKeys.Count then
    AKeyRow := ShortcutKeys.Count - 1;
  ShortcutKeys.ItemIndex := AKeyRow;
  UpdateKeyButtons;
end;

procedure TSettingsForm.UpdateKeyButtons;
var
  C, D: TCommand;
  Selected, AllDefault: Boolean;
begin
  Selected := SelectedCommand(C);
  AddKeyButton.Enabled := Selected and KeyAllowed(C, HotKeyEdit.HotKey) and
    (KeyIndex(FKeys[C], HotKeyEdit.HotKey) < 0);
  RemoveKeyButton.Enabled := Selected and (ShortcutKeys.ItemIndex >= 0);
  ResetCommandButton.Enabled := Selected and not SameShortcuts(FKeys[C], DefaultShortcuts(C));
  AllDefault := True;
  for D := Low(TCommand) to High(TCommand) do
    if not SameShortcuts(FKeys[D], DefaultShortcuts(D)) then
      AllDefault := False;
  ResetAllKeysButton.Enabled := not AllDefault;
end;

function TSettingsForm.FreeKeyFor(ACommand: TCommand; AKey: Word): Boolean;
var
  Holder: TCommand;   // the command that has AKey
begin
  Result := True;
  if not FindShortcutOwner(FKeys, AKey, Holder) or (Holder = ACommand) then
    Exit;
  Result := Confirm(Format(rsShortcutTaken, [TTyHotKey.ShortCutText(AKey),
    CommandName(Holder)]));
  if Result then
    FKeys[Holder] := WithoutKey(FKeys[Holder], AKey);
end;

procedure TSettingsForm.KeysChanged(AKeyRow: Integer);
begin
  ShowShortcuts(AKeyRow);
  Changed;
end;

{ Fires for the row let go of and the one chosen; either way the keys shown follow. }
procedure TSettingsForm.ShortcutListSelectItem(Sender: TObject; AIndex: Integer;
  ASelected: Boolean);
begin
  if csLoading in ComponentState then
    Exit;
  ShowCommandKeys(0);
end;

procedure TSettingsForm.ShortcutKeysSelectionChange(Sender: TObject; AUser: Boolean);
begin
  if csLoading in ComponentState then
    Exit;
  UpdateKeyButtons;
end;

{ A key recorded is no change yet: AddKeyButton gives it to the command. }
procedure TSettingsForm.HotKeyEditChange(Sender: TObject);
begin
  if csLoading in ComponentState then
    Exit;
  UpdateKeyButtons;
end;

{ The recorded key to the selected command, after the ones it has. Nothing when the command
  has it already or may not have it (KeyAllowed); a key another command has is asked about
  (FreeKeyFor). }
procedure TSettingsForm.AddKeyButtonClick(Sender: TObject);
var
  C: TCommand;
  Key: Word;
begin
  Key := HotKeyEdit.HotKey;
  if not SelectedCommand(C) or not KeyAllowed(C, Key) or (KeyIndex(FKeys[C], Key) >= 0) then
    Exit;
  if not FreeKeyFor(C, Key) then
    Exit;
  FKeys[C] := WithKey(FKeys[C], Key);
  KeysChanged(High(FKeys[C]));
end;

{ The key selected in ShortcutKeys off the selected command; the next one takes its row. }
procedure TSettingsForm.RemoveKeyButtonClick(Sender: TObject);
var
  C: TCommand;
  Row: Integer;
begin
  Row := ShortcutKeys.ItemIndex;
  if not SelectedCommand(C) or (Row < 0) or (Row > High(FKeys[C])) then
    Exit;
  FKeys[C] := WithoutKey(FKeys[C], FKeys[C][Row]);
  KeysChanged(Row);
end;

{ The selected command's default keys, and no others. A default key another command has now
  is given back only if the user says so, as any key added. }
procedure TSettingsForm.ResetCommandButtonClick(Sender: TObject);
var
  C: TCommand;
  Defaults, Keys: TShortcuts;
  I: Integer;
begin
  if not SelectedCommand(C) then
    Exit;
  Defaults := DefaultShortcuts(C);
  Keys := nil;
  for I := 0 to High(Defaults) do
    if FreeKeyFor(C, Defaults[I]) then
      Keys := WithKey(Keys, Defaults[I]);
  // a key taken back from another command makes Keys differ: same means nothing moved
  if SameShortcuts(Keys, FKeys[C]) then
    Exit;
  FKeys[C] := Keys;
  KeysChanged(0);
end;

{ Every command's default keys; they share none, so nothing is asked. }
procedure TSettingsForm.ResetAllKeysButtonClick(Sender: TObject);
var
  C: TCommand;
  Defaults: TShortcutMap;
  Same: Boolean;
begin
  Same := True;
  for C := Low(TCommand) to High(TCommand) do
  begin
    Defaults[C] := DefaultShortcuts(C);
    if not SameShortcuts(Defaults[C], FKeys[C]) then
      Same := False;
  end;
  if Same then
    Exit;
  FKeys := EffectiveShortcuts(Defaults);
  KeysChanged(0);
end;

end.
