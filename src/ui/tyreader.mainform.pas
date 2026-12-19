unit tyreader.mainform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, LCLType, Forms, Controls, StdCtrls, Menus, ActnList, ExtCtrls,
  Dialogs,
  tyControls.Form, tyControls.GlyphButtons, tyControls.Icons.Lucide, tyControls.Panel,
  tyControls.TyLabel, tyControls.TrackBar, tyControls.ScrollBar, tyControls.ListBox,
  tyControls.Menu, tyControls.Dialogs.FileDialog, tyControls.Hint,
  tyreader.jsonfile, tyreader.settings, tyreader.bookshelf, tyreader.session, tyreader.view,
  tyreader.settingsform;

type
  TMainForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    SettingsButton: TTyGlyphButton;
    ModeButton: TTyGlyphButton;
    OpenButton: TTyGlyphButton;
    BottomBar: TTyPanel;
    BottomRule: TTyPanel;
    StatusLabel: TTyLabel;
    ClockLabel: TTyLabel;
    PercentLabel: TTyLabel;
    ProgressTrack: TTyTrackBar;
    ReadScroll: TTyScrollBar;
    ReadHost: TTyPanel;
    RecentTitle: TTyLabel;
    RecentList: TTyListBox;
    LucideIcons: TTyLucideIconFont;
    ThemedHints: TTyHint;
    Actions: TActionList;
    actOpen: TAction;
    actCloseBook: TAction;
    actToggleMode: TAction;
    actSettings: TAction;
    actExit: TAction;
    ViewMenu: TTyPopupMenu;
    MenuOpen: TMenuItem;
    MenuCloseBook: TMenuItem;
    EncodingMenu: TMenuItem;
    EncAuto: TMenuItem;
    EncUTF8: TMenuItem;
    EncGBK: TMenuItem;
    EncBig5: TMenuItem;
    EncUTF16LE: TMenuItem;
    EncUTF16BE: TMenuItem;
    MenuSeparator: TMenuItem;
    MenuSettings: TMenuItem;
    MenuExit: TMenuItem;
    OpenDlg: TTyOpenDialog;
    SaveTimer: TTimer;
    ClockTimer: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormResize(Sender: TObject);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure actOpenExecute(Sender: TObject);
    procedure actCloseBookExecute(Sender: TObject);
    procedure actToggleModeExecute(Sender: TObject);
    procedure actSettingsExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
    procedure ViewMenuPopup(Sender: TObject);
    procedure EncodingClick(Sender: TObject);
    procedure ProgressTrackChange(Sender: TObject);
    procedure ProgressTrackMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ReadScrollChange(Sender: TObject);
    procedure ReadScrollScroll(Sender: TObject; ScrollCode: TScrollCode;
      var ScrollPos: Integer);
    procedure RecentListDblClick(Sender: TObject);
    procedure RecentListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SaveTimerTimer(Sender: TObject);
    procedure ClockTimerTimer(Sender: TObject);
  private
    FSettings: TReaderSettings;
    FLibrary: TLibrary;
    FSession: TReaderSession;
    FView: TTyReaderView;
    FRecent: TBookRecords;     // the books behind RecentList's rows; empty for the hint row
    FUpdatingProgress: Boolean;
    FSettingsReadOnly: Boolean;   // settings.json could not be read: never write it this run
    procedure ViewPositionChanged(Sender: TObject);
    procedure ViewResized(Sender: TObject);
    procedure SyncProgress;
    procedure ShowStatus(const AText: string);
    procedure ShowIdleStatus;
    procedure ShowReadingPage(AReading: Boolean);
    procedure RefreshRecentList;
    procedure RefreshEncodingMenu;
    procedure UpdateModeButton;
    procedure UpdateClock;
    procedure FocusView;
    procedure OpenRecent(AIndex: Integer);
    procedure RemoveRecent(AIndex: Integer);
    procedure RestoreWindowPlacement;
    procedure StoreWindowPlacement;
    function PersistState: string;
    procedure ApplyLook(const ASettings: TReaderSettings);
    function WriteSettings: string;
    function LoadWarning(ASettingsResult, ALibraryResult: TJsonLoadResult): string;
    procedure SettingsDialogChanged(Sender: TObject; const ASettings: TReaderSettings);
  protected
    { The settings dialog, loaded and connected; the caller shows and frees it. }
    function CreateSettingsDialog: TSettingsForm;
  public
    function OpenBookFile(const APath: string): Boolean;   // False + status text on failure; never a dialog
    procedure CloseBook;                                    // back to the recent-books page
    procedure ApplySettings(const ASettings: TReaderSettings);  // to controller, view, scroll bar; saves
    property Settings: TReaderSettings read FSettings;
    property View: TTyReaderView read FView;
    property Session: TReaderSession read FSession;
  end;

var
  MainForm: TMainForm;
  { The book to open at start-up, absolute; set by the program from its command line.
    Empty: the last book read, when the settings say so. }
  StartupBookPath: string = '';

implementation

uses
  tyControls.Controller,
  tyreader.paths, tyreader.encoding, tyreader.formats, tyreader.strings;

{$R *.lfm}

const
  ProgressScale = 10000;
  MaxRecent = 50;

function PercentText(AProgress: Double): string;
var
  Fmt: TFormatSettings;
begin
  Fmt := DefaultFormatSettings;
  Fmt.DecimalSeparator := '.';
  Result := FormatFloat('0.00', AProgress * 100, Fmt) + '%';
end;

{ TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
var
  SettingsResult: TJsonLoadResult;
  Notice, Book: string;
  Last: TBookRecords;
begin
  SettingsResult := LoadSettings(SettingsFileName, FSettings);
  // an intact file that could not be read now must not be replaced by defaults
  FSettingsReadOnly := SettingsResult = jlUnreadable;
  FLibrary := TLibrary.Create(LibraryFileName);
  FSession := TReaderSession.Create(FLibrary);

  FView := TTyReaderView.Create(Self);
  FView.Visible := False;
  // the designed size until the first layout pass, so a window that is never shown pages sensibly
  FView.SetBounds(0, 0, ReadHost.ClientWidth, ReadHost.ClientHeight);
  FView.Align := alClient;
  FView.Parent := ReadHost;
  FView.PopupMenu := ViewMenu;
  FView.OnPositionChanged := @ViewPositionChanged;
  FView.OnResize := @ViewResized;

  OpenDlg.Filter := BookFileFilter;
  OpenDlg.Title := rsOpenDialogTitle;
  actOpen.Hint := rsHintOpen;
  actSettings.Hint := rsHintSettings;

  RestoreWindowPlacement;
  ApplyLook(FSettings);
  AllowDropFiles := True;
  UpdateClock;
  ShowReadingPage(False);
  ShowIdleStatus;

  // said once, here: what went wrong loading or saving, then why a start-up book did not open
  Notice := Trim(LoadWarning(SettingsResult, FLibrary.LoadResult) + ' ' + WriteSettings);
  Book := StartupBookPath;
  if (Book = '') and FSettings.RestoreLastBook then
  begin
    Last := FLibrary.Recent(1);
    if Length(Last) > 0 then
      Book := Last[0].Path;
  end;
  if (Book <> '') and not OpenBookFile(Book) then
    Notice := Trim(Notice + ' ' + StatusLabel.Caption);
  if Notice <> '' then
    ShowStatus(Notice);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  // nothing may reach the session once it is gone
  SaveTimer.Enabled := False;
  ClockTimer.Enabled := False;
  if FSession <> nil then
    PersistState;   // a failure has nobody left to tell
  if FView <> nil then
  begin
    FView.OnResize := nil;
    FView.OnPositionChanged := nil;
  end;
  FreeAndNil(FSession);
  FreeAndNil(FLibrary);
end;

procedure TMainForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
var
  Failure: string;
begin
  Failure := PersistState;
  if Failure <> '' then
    ShowStatus(Failure);
end;

procedure TMainForm.FormResize(Sender: TObject);
begin
  SyncProgress;
end;

procedure TMainForm.FormDropFiles(Sender: TObject; const FileNames: array of string);
begin
  if Length(FileNames) > 0 then
    OpenBookFile(FileNames[0]);
end;

function TMainForm.LoadWarning(ASettingsResult, ALibraryResult: TJsonLoadResult): string;
begin
  Result := '';
  case ASettingsResult of
    jlCorrupt: Result := rsSettingsReset;
    jlUnreadable: Result := rsSettingsUnreadable;
  end;
  case ALibraryResult of
    jlCorrupt: Result := Trim(Result + ' ' + rsLibraryReset);
    jlUnreadable: Result := Trim(Result + ' ' + rsLibraryUnreadable);
  end;
end;

function TMainForm.OpenBookFile(const APath: string): Boolean;
var
  Error: string;
  Place: Integer;
begin
  // the session frees the current document once the new one has loaded: the view lets go
  // of it first
  Place := FView.Position;
  FView.SetDoc(nil, 0);
  // the library keeps the path; a relative one would not be found from elsewhere
  Result := FSession.Open(ExpandFileName(APath), Now, Error);
  if Result then
  begin
    FView.SetDoc(FSession.Doc, FSession.StartPos);
    ShowReadingPage(True);
    Caption := Format(rsTitleWithBook, [FSession.Book.Title]);
    ShowStatus(FSession.Book.Title);
    FocusView;
  end
  else if FSession.IsOpen then
  begin
    // the book being read is still open: back on screen where it was
    FView.SetDoc(FSession.Doc, Place);
    ShowReadingPage(True);
    ShowStatus(Error);
  end
  else
  begin
    ShowReadingPage(False);
    Caption := rsAppTitle;
    ShowStatus(Error);
  end;
end;

procedure TMainForm.CloseBook;
var
  Failure: string;
begin
  FView.SetDoc(nil, 0);
  Failure := '';
  try
    FSession.Close;
  except
    on E: Exception do
      Failure := Format(rsSaveFailed, [E.Message]);
  end;
  Caption := rsAppTitle;
  ShowReadingPage(False);
  if Failure <> '' then
    ShowStatus(Failure)
  else
    ShowIdleStatus;
end;

procedure TMainForm.ApplySettings(const ASettings: TReaderSettings);
var
  Failure: string;
begin
  ApplyLook(ASettings);
  Failure := WriteSettings;
  if Failure <> '' then
    ShowStatus(Failure);
end;

{ Everything ApplySettings does but the save. }
procedure TMainForm.ApplyLook(const ASettings: TReaderSettings);
begin
  FSettings := ASettings;
  TyDefaultController.ThemeName := FSettings.ThemeName;
  TyDefaultController.Mode := FSettings.ThemeMode;
  FView.ApplySettings(FSettings);
  ReadScroll.Visible := FSettings.ShowScrollBar and FView.HasDoc;
  UpdateModeButton;
  SyncProgress;
end;

{ The only place settings are written. Nothing is written in a run whose settings file
  could not be read. The failure as status text, '' when saved (or skipped). }
function TMainForm.WriteSettings: string;
begin
  Result := '';
  if FSettingsReadOnly then
    Exit;
  try
    SaveSettings(SettingsFileName, FSettings);
  except
    on E: Exception do
      Result := Format(rsSaveFailed, [E.Message]);
  end;
end;

procedure TMainForm.ViewPositionChanged(Sender: TObject);
begin
  SyncProgress;
end;

procedure TMainForm.ViewResized(Sender: TObject);
begin
  SyncProgress;
end;

{ Brings the session and the progress controls to where the view is. Setting the two
  controls does not move the view back. }
procedure TMainForm.SyncProgress;
var
  Value: Integer;
begin
  if FView = nil then
    Exit;
  if FView.HasDoc then
  begin
    FSession.NotePosition(FView.Position);
    Value := Round(FView.Progress * ProgressScale);
    PercentLabel.Caption := PercentText(FView.Progress);
  end
  else
  begin
    Value := 0;
    PercentLabel.Caption := '';
  end;
  FUpdatingProgress := True;
  try
    ProgressTrack.Position := Value;
    ReadScroll.Position := Value;
  finally
    FUpdatingProgress := False;
  end;
end;

procedure TMainForm.ProgressTrackChange(Sender: TObject);
begin
  if FUpdatingProgress or (FView = nil) or not FView.HasDoc then
    Exit;
  FView.GotoProgress(ProgressTrack.Position / ProgressScale);
end;

procedure TMainForm.ProgressTrackMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FocusView;   // the keys page the book, not the track
end;

procedure TMainForm.ReadScrollChange(Sender: TObject);
begin
  if FUpdatingProgress or (FView = nil) or not FView.HasDoc then
    Exit;
  FView.GotoProgress(ReadScroll.Position / ProgressScale);
end;

{ The arrows and the track page the book by its own lines and pages; dragging the thumb
  goes through ReadScrollChange. }
procedure TMainForm.ReadScrollScroll(Sender: TObject; ScrollCode: TScrollCode;
  var ScrollPos: Integer);
begin
  if (FView = nil) or not FView.HasDoc then
    Exit;
  case ScrollCode of
    scLineUp: FView.PrevLine;
    scLineDown: FView.NextLine;
    scPageUp: FView.PrevPage;
    scPageDown: FView.NextPage;
  else
    Exit;
  end;
  ScrollPos := ReadScroll.Position;
end;

procedure TMainForm.ShowStatus(const AText: string);
begin
  StatusLabel.Caption := AText;
  StatusLabel.Hint := AText;
end;

procedure TMainForm.ShowIdleStatus;
begin
  if FSession.IsOpen then
    ShowStatus(FSession.Book.Title)
  else
    ShowStatus(Format(rsLibraryCount, [FLibrary.Count]));
end;

procedure TMainForm.ShowReadingPage(AReading: Boolean);
begin
  if not AReading then
    RefreshRecentList;
  RecentTitle.Visible := not AReading;
  RecentList.Visible := not AReading;
  FView.Visible := AReading;
  ReadScroll.Visible := AReading and FSettings.ShowScrollBar;
  ProgressTrack.Enabled := AReading;
  actCloseBook.Enabled := AReading;
  RefreshEncodingMenu;
  SyncProgress;
  if not AReading and RecentList.CanSetFocus then
    RecentList.SetFocus;
end;

procedure TMainForm.RefreshRecentList;
var
  I, Percent: Integer;
  Rec: TBookRecord;
  Row, Day: string;
begin
  FRecent := FLibrary.Recent(MaxRecent);
  RecentList.Items.BeginUpdate;
  try
    RecentList.Items.Clear;
    for I := 0 to High(FRecent) do
    begin
      Rec := FRecent[I];
      if Rec.TextLength > 0 then
        Percent := Trunc(Int64(Rec.Position) * 100 / Rec.TextLength)
      else
        Percent := 0;
      if Rec.LastRead > 0 then
        Day := FormatDateTime('yyyy-mm-dd', Rec.LastRead)
      else
        Day := '—';
      Row := Format(rsRecentRow, [Rec.Title, Percent, Day]);
      if not FileExists(Rec.Path) then
        Row := Row + rsRecentFileMissing;
      RecentList.Items.Add(Row);
    end;
    if Length(FRecent) = 0 then
      RecentList.Items.Add(rsRecentEmpty);
  finally
    RecentList.Items.EndUpdate;
  end;
  if Length(FRecent) > 0 then
    RecentList.ItemIndex := 0
  else
    RecentList.ItemIndex := -1;
end;

procedure TMainForm.RefreshEncodingMenu;
var
  I: Integer;
  Current: TBookEncoding;
begin
  EncodingMenu.Enabled := FSession.IsOpen;
  if not FSession.IsOpen then
    Exit;
  Current := NameToEncoding(FSession.Book.Encoding);
  for I := 0 to EncodingMenu.Count - 1 do
    EncodingMenu.Items[I].Checked := EncodingMenu.Items[I].Tag = Ord(Current);
end;

procedure TMainForm.UpdateModeButton;
begin
  if FSettings.ThemeMode = 'dark' then
  begin
    ModeButton.GlyphName := 'sun';
    actToggleMode.Hint := rsHintLightMode;
  end
  else
  begin
    ModeButton.GlyphName := 'moon';
    actToggleMode.Hint := rsHintDarkMode;
  end;
end;

procedure TMainForm.UpdateClock;
begin
  ClockLabel.Caption := FormatDateTime('hh:nn', Now);
end;

procedure TMainForm.FocusView;
begin
  if FView.CanSetFocus then
    FView.SetFocus;
end;

procedure TMainForm.OpenRecent(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(FRecent)) then
    OpenBookFile(FRecent[AIndex].Path);
end;

procedure TMainForm.RemoveRecent(AIndex: Integer);
var
  Rec: TBookRecord;
begin
  if (AIndex < 0) or (AIndex > High(FRecent)) then
    Exit;
  Rec := FRecent[AIndex];
  if FSession.Book = Rec then
    CloseBook;
  FRecent := nil;   // Remove frees the record
  FLibrary.Remove(Rec);
  RefreshRecentList;
  if RecentList.ItemIndex >= 0 then
    RecentList.ItemIndex := Min(AIndex, RecentList.Count - 1);
  try
    FLibrary.Save;
    ShowIdleStatus;
  except
    on E: Exception do
      ShowStatus(Format(rsSaveFailed, [E.Message]));
  end;
end;

procedure TMainForm.RecentListDblClick(Sender: TObject);
begin
  OpenRecent(RecentList.ItemIndex);
end;

procedure TMainForm.RecentListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  case Key of
    VK_RETURN: OpenRecent(RecentList.ItemIndex);
    VK_DELETE: RemoveRecent(RecentList.ItemIndex);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TMainForm.ViewMenuPopup(Sender: TObject);
begin
  RefreshEncodingMenu;
end;

procedure TMainForm.EncodingClick(Sender: TObject);
var
  Error: string;
  Place: Integer;
begin
  if not FSession.IsOpen then
    Exit;
  // the session frees the current document on success: the view lets go of it first
  Place := FView.Position;
  FView.SetDoc(nil, 0);
  if FSession.ChangeEncoding(TBookEncoding((Sender as TMenuItem).Tag), Error) then
    FView.SetDoc(FSession.Doc, FSession.StartPos)
  else
  begin
    FView.SetDoc(FSession.Doc, Place);
    ShowStatus(Error);
  end;
  RefreshEncodingMenu;
end;

procedure TMainForm.actOpenExecute(Sender: TObject);
begin
  if OpenDlg.Execute then
    OpenBookFile(OpenDlg.FileName);
end;

procedure TMainForm.actCloseBookExecute(Sender: TObject);
begin
  CloseBook;
end;

procedure TMainForm.actToggleModeExecute(Sender: TObject);
var
  S: TReaderSettings;
begin
  S := FSettings;
  if S.ThemeMode = 'dark' then
    S.ThemeMode := 'light'
  else
    S.ThemeMode := 'dark';
  ApplySettings(S);
end;

procedure TMainForm.actSettingsExecute(Sender: TObject);
var
  Dialog: TSettingsForm;
begin
  Dialog := CreateSettingsDialog;
  try
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

function TMainForm.CreateSettingsDialog: TSettingsForm;
begin
  Result := TSettingsForm.Create(Self);
  Result.LoadFrom(FSettings);
  Result.OnSettingsChanged := @SettingsDialogChanged;
end;

{ Every change in the dialog is applied, and saved, as it is made. }
procedure TMainForm.SettingsDialogChanged(Sender: TObject; const ASettings: TReaderSettings);
begin
  ApplySettings(ASettings);
end;

procedure TMainForm.actExitExecute(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.SaveTimerTimer(Sender: TObject);
begin
  try
    FSession.Flush;
  except
    on E: Exception do
      ShowStatus(Format(rsSaveFailed, [E.Message]));
  end;
end;

procedure TMainForm.ClockTimerTimer(Sender: TObject);
begin
  UpdateClock;
end;

procedure TMainForm.RestoreWindowPlacement;
var
  R, Band, Hit: TRect;
  I: Integer;
  OnScreen: Boolean;
begin
  if (FSettings.WindowWidth > 0) and (FSettings.WindowHeight > 0) then
  begin
    R := Bounds(FSettings.WindowLeft, FSettings.WindowTop, FSettings.WindowWidth,
      FSettings.WindowHeight);
    // the top strip must be reachable, or the user could not move the window back
    Band := Rect(R.Left, R.Top, R.Right, R.Top + 32);
    Hit := Rect(0, 0, 0, 0);
    OnScreen := False;
    for I := 0 to Screen.MonitorCount - 1 do
      if IntersectRect(Hit, Band, Screen.Monitors[I].WorkareaRect)
        and (Hit.Right - Hit.Left >= 100) and (Hit.Bottom - Hit.Top >= 16) then
        OnScreen := True;
    if OnScreen then
    begin
      Position := poDesigned;
      BoundsRect := R;
    end;
  end;
  if FSettings.WindowMaximized then
    WindowState := wsMaximized;
end;

procedure TMainForm.StoreWindowPlacement;
begin
  case WindowState of
    wsNormal:
      begin
        FSettings.WindowLeft := Left;
        FSettings.WindowTop := Top;
        FSettings.WindowWidth := Width;
        FSettings.WindowHeight := Height;
        FSettings.WindowMaximized := False;
      end;
    wsMaximized:
      FSettings.WindowMaximized := True;   // keep the normal bounds stored last time
  end;
end;

{ Saves everything a later run needs; FormClose and FormDestroy each do it, so either
  alone is enough. The failure as status text, '' when everything was saved. }
function TMainForm.PersistState: string;
begin
  StoreWindowPlacement;
  Result := WriteSettings;
  if FSession.IsOpen then
  begin
    FView.SetDoc(nil, 0);
    try
      FSession.Close;
    except
      on E: Exception do
        Result := Format(rsSaveFailed, [E.Message]);
    end;
  end;
end;

end.
