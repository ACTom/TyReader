unit tyreader.tocrulesform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls,
  tyControls.Form, tyControls.TyLabel, tyControls.Button, tyControls.Edit,
  tyControls.ComboBox, tyControls.ListBox,
  tyreader.textdoc, tyreader.hanconv;

type
  { Chooses how a book's chapters are found: automatic, a preset, or a regular expression.
    Every change rebuilds a preview from the document, so the user sees the chapters before
    applying: loading and choosing a preset at once, typing once it pauses for 300 ms (a
    pattern that backtracks without end would freeze every keystroke). The preview converts
    the pattern as the book is shown, as the session does; Pattern stays as typed. The dialog
    stores nothing; the caller reads Pattern after mrOk. }
  TTocRulesForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    PresetLabel: TTyLabel;
    PresetCombo: TTyComboBox;
    PatternLabel: TTyLabel;
    PatternEdit: TTyEdit;
    HintLabel: TTyLabel;
    PreviewList: TTyListBox;
    ApplyButton: TTyButton;
    CancelButton: TTyButton;
    PreviewTimer: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure PresetComboChange(Sender: TObject);
    procedure PatternEditChange(Sender: TObject);
    procedure PreviewTimerTimer(Sender: TObject);
  private
    FDoc: TTextDoc;          // not owned
    FConversion: THanConversion;   // how FDoc is shown
    FLoading: Boolean;
    procedure RefreshPreview;
    function GetPattern: UnicodeString;
  public
    { Does not take ADoc over; it must outlive the form. '' = automatic. AConversion: how ADoc
      is shown (the session's Conversion). }
    procedure LoadFrom(ADoc: TTextDoc; const APattern: UnicodeString;
      AConversion: THanConversion = hcNone);
    { What Apply would store; '' = automatic. }
    property Pattern: UnicodeString read GetPattern;
  end;

implementation

uses
  tyreader.toc, tyreader.strings;

{$R *.lfm}

const
  AutoItem = 0;
  CustomItem = 4;   // the presets are items 1..TocPresetCount, in TocPresetKey order

procedure TTocRulesForm.FormCreate(Sender: TObject);
begin
  PresetCombo.Items.Add(rsTocPresetAuto);
  PresetCombo.Items.Add(rsTocPresetChinese);
  PresetCombo.Items.Add(rsTocPresetEnglish);
  PresetCombo.Items.Add(rsTocPresetNumber);
  PresetCombo.Items.Add(rsTocPresetCustom);
  PresetCombo.ItemIndex := AutoItem;
  PatternEdit.ReadOnly := True;
end;

function TTocRulesForm.GetPattern: UnicodeString;
begin
  if PresetCombo.ItemIndex = AutoItem then
    Result := ''
  else
    Result := UTF8Decode(PatternEdit.Text);
end;

procedure TTocRulesForm.LoadFrom(ADoc: TTextDoc; const APattern: UnicodeString;
  AConversion: THanConversion);
var
  I, Item: Integer;
begin
  FDoc := ADoc;
  FConversion := AConversion;
  FLoading := True;
  try
    Item := CustomItem;
    if APattern = '' then
      Item := AutoItem
    else
      for I := 0 to TocPresetCount - 1 do
        if APattern = TocPresetPattern(I) then
          Item := I + 1;
    PresetCombo.ItemIndex := Item;
    PatternEdit.Text := UTF8Encode(APattern);
    PatternEdit.ReadOnly := Item <> CustomItem;
  finally
    FLoading := False;
  end;
  RefreshPreview;
end;

procedure TTocRulesForm.PresetComboChange(Sender: TObject);
var
  Item: Integer;
begin
  if FLoading then
    Exit;
  Item := PresetCombo.ItemIndex;
  FLoading := True;   // the text written below is not the user typing
  try
    if Item = AutoItem then
      PatternEdit.Text := ''
    else if Item <> CustomItem then
      PatternEdit.Text := UTF8Encode(TocPresetPattern(Item - 1));
    PatternEdit.ReadOnly := Item <> CustomItem;
  finally
    FLoading := False;
  end;
  RefreshPreview;
end;

procedure TTocRulesForm.PatternEditChange(Sender: TObject);
begin
  if FLoading then
    Exit;
  if PresetCombo.ItemIndex <> CustomItem then
  begin
    FLoading := True;
    try
      PresetCombo.ItemIndex := CustomItem;
    finally
      FLoading := False;
    end;
  end;
  PatternEdit.ReadOnly := False;
  // the wait starts again with every change
  PreviewTimer.Enabled := False;
  PreviewTimer.Enabled := True;
end;

procedure TTocRulesForm.PreviewTimerTimer(Sender: TObject);
begin
  RefreshPreview;
end;

{ Apply during the pause: the waiting preview runs first, and a pattern that fails keeps the
  dialog open with the reason shown. }
procedure TTocRulesForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if ModalResult <> mrOk then
    Exit;
  if PreviewTimer.Enabled then
    RefreshPreview;
  CanClose := ApplyButton.Enabled;
end;

procedure TTocRulesForm.RefreshPreview;
var
  Toc: TTocEntries;
  Truncated, Ok: Boolean;
  Error: string;
  I: Integer;
begin
  PreviewTimer.Enabled := False;
  PreviewList.Items.BeginUpdate;
  try
    PreviewList.Items.Clear;
    Toc := nil;
    Error := '';
    if FDoc = nil then
      Ok := True
    else
      Ok := BuildToc(FDoc, ConvertHan(Pattern, FConversion), Toc, Truncated, Error);
    if Ok then
      for I := 0 to High(Toc) do
        PreviewList.Items.Add(UTF8Encode(Toc[I].Title));
  finally
    PreviewList.Items.EndUpdate;
  end;
  ApplyButton.Enabled := Ok;
  if not Ok then
    HintLabel.Caption := Format(rsSearchBadPattern, [Error])
  else if Length(Toc) = 0 then
    HintLabel.Caption := rsTocNoMatch
  else
    HintLabel.Caption := Format(rsTocFound, [Length(Toc)]);
end;

end.
