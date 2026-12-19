unit tyreader.tocrulesform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls,
  tyControls.Form, tyControls.TyLabel, tyControls.Button, tyControls.Edit,
  tyControls.ComboBox, tyControls.ListBox,
  tyreader.textdoc;

type
  { Chooses how a book's chapters are found: automatic, a preset, or a regular expression.
    Every change rebuilds a preview from the document, so the user sees the chapters before
    applying. The dialog stores nothing; the caller reads Pattern after mrOk. }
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
    procedure FormCreate(Sender: TObject);
    procedure PresetComboChange(Sender: TObject);
    procedure PatternEditChange(Sender: TObject);
  private
    FDoc: TTextDoc;          // not owned
    FLoading: Boolean;
    procedure RefreshPreview;
    function GetPattern: UnicodeString;
  public
    { Does not take ADoc over; it must outlive the form. '' = automatic. }
    procedure LoadFrom(ADoc: TTextDoc; const APattern: UnicodeString);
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

procedure TTocRulesForm.LoadFrom(ADoc: TTextDoc; const APattern: UnicodeString);
var
  I, Item: Integer;
begin
  FDoc := ADoc;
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
  RefreshPreview;
end;

procedure TTocRulesForm.RefreshPreview;
var
  Toc: TTocEntries;
  Truncated, Ok: Boolean;
  Error: string;
  I: Integer;
begin
  PreviewList.Items.BeginUpdate;
  try
    PreviewList.Items.Clear;
    Toc := nil;
    Error := '';
    if FDoc = nil then
      Ok := True
    else
      Ok := BuildToc(FDoc, Pattern, Toc, Truncated, Error);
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
