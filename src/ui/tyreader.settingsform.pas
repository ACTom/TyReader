unit tyreader.settingsform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls,
  tyControls.Types, tyControls.Form, tyControls.PageControl, tyControls.TabSheet,
  tyControls.TyLabel, tyControls.SpinEdit, tyControls.ComboBox, tyControls.CheckBox,
  tyControls.Button, tyControls.ColorButton, tyControls.Panel, tyControls.TrackBar,
  tyControls.Dialogs.Font, tyControls.Dialogs.FileDialog,
  tyreader.settings;

type
  TSettingsChangedEvent = procedure(Sender: TObject; const ASettings: TReaderSettings) of object;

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
    ShortcutsPage: TTyTabSheet;
    GeneralPage: TTyTabSheet;
    ThemeLabel: TTyLabel;
    ThemeCombo: TTyComboBox;
    ModeLabel: TTyLabel;
    ModeCombo: TTyComboBox;
    RestoreCheck: TTyCheckBox;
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
  private
    FBase: TReaderSettings;      // what LoadFrom was given; the controls are laid over it
    FFontName: string;
    FPicture: string;            // the background picture; '' none
    FLoading: Boolean;
    FOnSettingsChanged: TSettingsChangedEvent;
    FOnSaveSettings: TNotifyEvent;
    procedure ShowFontName;
    procedure ShowPicture;
    { What follows other controls: the custom colour controls are for 'custom' only, the
      speed control is the chosen mode's, the preview wears the scheme. }
    procedure UpdateDependents;
    function PreviewStyle: string;
    { The controls' values in the fields CopyEditedFields copies; the others are empty. }
    function ControlValues: TReaderSettings;
    procedure Changed;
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
  end;

{ The one list of the fields the dialog edits: copies them from ASrc into ADest and leaves
  every other field (where the window was, the sidebar) as ADest has it. Current lays the
  controls over the loaded record with it; the defaults button resets with it. }
procedure CopyEditedFields(var ADest: TReaderSettings; const ASrc: TReaderSettings);

implementation

uses
  tyControls.BuiltinThemes,
  tyreader.strings;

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
  // Shortcuts: not yet; they join this list with the shortcuts page
  ADest.RestoreLastBook := ASrc.RestoreLastBook;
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

{ TSettingsForm }

procedure TSettingsForm.FormCreate(Sender: TObject);
var
  ThemeName: string;
begin
  for ThemeName in TyBuiltinThemeNames do
    ThemeCombo.Items.Add(ThemeName);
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
  Result.RestoreLastBook := RestoreCheck.Checked;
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

end.
