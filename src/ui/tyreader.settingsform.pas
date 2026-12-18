unit tyreader.settingsform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls,
  tyControls.Form, tyControls.PageControl, tyControls.TabSheet, tyControls.TyLabel,
  tyControls.SpinEdit, tyControls.ComboBox, tyControls.CheckBox, tyControls.Button,
  tyControls.Dialogs.Font,
  tyreader.settings;

type
  TSettingsChangedEvent = procedure(Sender: TObject; const ASettings: TReaderSettings) of object;

  { The preferences, applied as they are changed: every edit reports the whole record
    through OnSettingsChanged. There is nothing to confirm or cancel. }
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
    ScrollBarCheck: TTyCheckBox;
    GeneralPage: TTyTabSheet;
    ThemeLabel: TTyLabel;
    ThemeCombo: TTyComboBox;
    ModeLabel: TTyLabel;
    ModeCombo: TTyComboBox;
    WheelLinesLabel: TTyLabel;
    WheelLinesEdit: TTySpinEdit;
    WheelLinesUnit: TTyLabel;
    RestoreCheck: TTyCheckBox;
    DefaultsButton: TTyButton;
    CloseButton: TTyButton;
    FontDlg: TTyFontDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure ControlChanged(Sender: TObject);
    procedure FontButtonClick(Sender: TObject);
    procedure FontDefaultButtonClick(Sender: TObject);
    procedure DefaultsButtonClick(Sender: TObject);
  private
    FBase: TReaderSettings;      // what LoadFrom was given; the controls are laid over it
    FFontName: string;
    FLoading: Boolean;
    FOnSettingsChanged: TSettingsChangedEvent;
    procedure ShowFontName;
    procedure Changed;
  public
    procedure LoadFrom(const ASettings: TReaderSettings);   // fills the controls; fires nothing
    function Current: TReaderSettings;                      // what the controls say now
    property OnSettingsChanged: TSettingsChangedEvent read FOnSettingsChanged write FOnSettingsChanged;
  end;

implementation

uses
  tyControls.BuiltinThemes,
  tyreader.strings;

{$R *.lfm}

const
  ModeNames: array[0..1] of string = ('light', 'dark');   // ModeCombo's rows, in order
  LclDefaultFontName = 'default';

{ The row whose text is exactly AName, -1 when there is none. }
function ExactIndex(AItems: TStrings; const AName: string): Integer;
begin
  for Result := 0 to AItems.Count - 1 do
    if AItems[Result] = AName then
      Exit;
  Result := -1;
end;

{ TSettingsForm }

procedure TSettingsForm.FormCreate(Sender: TObject);
var
  ThemeName: string;
begin
  for ThemeName in TyBuiltinThemeNames do
    ThemeCombo.Items.Add(ThemeName);
  LoadFrom(DefaultSettings);
end;

{ A number still being typed is committed by leaving the field; closing the dialog leaves
  it too. }
procedure TSettingsForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if ActiveControl is TTySpinEdit then
    ActiveControl.EditingDone;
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
    MarginLeftEdit.Value := ASettings.MarginLeft;
    MarginRightEdit.Value := ASettings.MarginRight;
    MarginTopEdit.Value := ASettings.MarginTop;
    MarginBottomEdit.Value := ASettings.MarginBottom;
    ScrollBarCheck.Checked := ASettings.ShowScrollBar;
    // an unknown theme selects nothing, and Current hands the stored name back
    ThemeCombo.ItemIndex := ExactIndex(ThemeCombo.Items, ASettings.ThemeName);
    if ASettings.ThemeMode = ModeNames[1] then
      ModeCombo.ItemIndex := 1
    else
      ModeCombo.ItemIndex := 0;
    WheelLinesEdit.Value := ASettings.WheelLines;
    RestoreCheck.Checked := ASettings.RestoreLastBook;
  finally
    FLoading := False;
  end;
end;

function TSettingsForm.Current: TReaderSettings;
begin
  Result := FBase;
  Result.FontName := FFontName;
  Result.FontSize := FontSizeEdit.Value;
  Result.LineSpacingPct := LineSpacingEdit.Value;
  Result.ParaSpacing := ParaSpacingEdit.Value;
  Result.IndentChars := IndentEdit.Value;
  Result.MarginLeft := MarginLeftEdit.Value;
  Result.MarginRight := MarginRightEdit.Value;
  Result.MarginTop := MarginTopEdit.Value;
  Result.MarginBottom := MarginBottomEdit.Value;
  Result.ShowScrollBar := ScrollBarCheck.Checked;
  if ThemeCombo.ItemIndex >= 0 then
    Result.ThemeName := ThemeCombo.Items[ThemeCombo.ItemIndex];
  if ModeCombo.ItemIndex in [Low(ModeNames)..High(ModeNames)] then
    Result.ThemeMode := ModeNames[ModeCombo.ItemIndex];
  Result.WheelLines := WheelLinesEdit.Value;
  Result.RestoreLastBook := RestoreCheck.Checked;
end;

procedure TSettingsForm.ShowFontName;
begin
  if FFontName = '' then
    FontButton.Caption := rsDefaultFont
  else
    FontButton.Caption := FFontName;
  FontDefaultButton.Enabled := FFontName <> '';
end;

procedure TSettingsForm.Changed;
begin
  if Assigned(FOnSettingsChanged) then
    FOnSettingsChanged(Self, Current);
end;

{ Shared by every field: the spin edits' OnValueChange (a committed number), the combo
  boxes' and check boxes' OnChange. Each of them also fires when code sets it. }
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
    FFontName := ''
  else
    FFontName := FontDlg.Font.Name;
  ShowFontName;
  Changed;
end;

procedure TSettingsForm.FontDefaultButtonClick(Sender: TObject);
begin
  FFontName := '';
  ShowFontName;
  Changed;
end;

{ Every preference back to its default; where the window was is not a preference. }
procedure TSettingsForm.DefaultsButtonClick(Sender: TObject);
var
  S: TReaderSettings;
begin
  S := DefaultSettings;
  S.WindowLeft := FBase.WindowLeft;
  S.WindowTop := FBase.WindowTop;
  S.WindowWidth := FBase.WindowWidth;
  S.WindowHeight := FBase.WindowHeight;
  S.WindowMaximized := FBase.WindowMaximized;
  LoadFrom(S);
  Changed;
end;

end.
