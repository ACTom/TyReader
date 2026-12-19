unit test.mainform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Controls, StdCtrls, Graphics, LCLType, FileUtil, fpcunit, testregistry,
  tyControls.Controller, tyControls.Panel, tyControls.TyLabel, tyControls.TrackBar,
  tyControls.ScrollBar, tyControls.ListBox, tyControls.Button, tyControls.Form,
  tyreader.paths, tyreader.settings, tyreader.strings, tyreader.mainform, test.view,
  test.support;

type
  TMainFormTest = class(TTestCase)
  private
    F: TMainForm;
    FDir: string;
    FBook: string;
    procedure WriteFile(const AName: string; const ABytes: RawByteString);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure StartsOnTheRecentPage;
    procedure OpensABook;
    procedure MissingBookStaysOnTheRecentPage;
    procedure RemembersThePlaceAcrossRuns;
    procedure PlaceSurvivesLaunchesAtAnotherSize;
    procedure DeletedLastBookDoesNotBlockStartup;
    procedure ProgressControlsFollowTheView;
    procedure ToggleModePersists;
    procedure CloseBookReturnsToTheList;
    procedure CorruptSettingsStillStart;
    procedure CorruptLibraryIsReported;
    procedure UnreadableLibraryIsReported;
    procedure DraggingTheTrackMovesTheView;
    procedure ScrollBarFollowsTheSetting;
    procedure EncodingMenuFollowsTheBook;
    procedure ChangingTheEncodingReloads;
    procedure FailedEncodingChangeKeepsTheView;
    procedure FailedOpenKeepsTheBookOnScreen;
    procedure DestroyStopsTimersFirst;
    procedure HandlersWithoutAViewDoNothing;
    procedure EmptyLibraryShowsAHint;
    procedure DeleteKeyRemovesTheOpenBook;
    procedure WritesWindowSample;
    procedure UnreadableSettingsAreNotOverwritten;
    procedure StartupBookPathIsOpened;
    procedure RelativePathIsStoredAbsolute;
    procedure LeavesTheGlobalThemeAsTheRunnerSetIt;
  end;

{ The global theme the test runner sets up for the whole run; every test that lets a form
  touch it puts it back. }
procedure RestoreGlobalTheme;

implementation

const
  ParagraphHead = '　　第';
  ParagraphMark = '段';
  Paragraph ='　　雨是从傍晚开始下的。起初只是零星的几点，打在青石板上，洇出一个个铜钱大小的深色圆斑；' +
    '到了掌灯时分，便连成了线，顺着屋檐淌下来，在门前积成一汪浅浅的水。';

{ UTF-8 bytes of a book of AParagraphs paragraphs. }
function BookText(AParagraphs: Integer): RawByteString;
var
  I: Integer;
  Text: UnicodeString;
begin
  Text := '';
  for I := 1 to AParagraphs do
    Text := Text + ParagraphHead + UnicodeString(IntToStr(I)) + ParagraphMark + Paragraph + #10;
  Result := UTF8Encode(Text);
end;

procedure RestoreGlobalTheme;
begin
  TyDefaultController.Mode := 'light';
end;

{ False when the platform lets another handle read a file this process holds exclusively. }
function LockIsEnforced(const AFileName: string): Boolean;
var
  S: TFileStream;
begin
  try
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    S.Free;
    Result := False;
  except
    on Exception do
      Result := True;
  end;
end;

procedure TMainFormTest.WriteFile(const AName: string; const ABytes: RawByteString);
var
  S: TFileStream;
begin
  S := TFileStream.Create(AName, fmCreate);
  try
    if ABytes <> '' then
      S.WriteBuffer(ABytes[1], Length(ABytes));
  finally
    S.Free;
  end;
end;

procedure TMainFormTest.SetUp;
begin
  StartupBookPath := '';
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyreader-mainform-%d-%d', [GetProcessID, GetTickCount64]);
  ForceDirectories(FDir);
  FDir := IncludeTrailingPathDelimiter(FDir);
  OverrideDataDir(FDir);
  FBook := FDir + 'book.txt';
  WriteFile(FBook, BookText(300));
  if TestName = 'CorruptSettingsStillStart' then
    WriteFile(FDir + 'settings.json', '{{{');
  if TestName = 'CorruptLibraryIsReported' then
    WriteFile(FDir + 'library.json', '{{{');
  if (TestName <> 'UnreadableLibraryIsReported') and
    (TestName <> 'UnreadableSettingsAreNotOverwritten') and
    (TestName <> 'StartupBookPathIsOpened') then
    F := TMainForm.Create(nil);
end;

procedure TMainFormTest.TearDown;

  procedure RemoveTree(const ADir: string);
  var
    Info: TSearchRec;
  begin
    if FindFirst(ADir + '*', faAnyFile, Info) = 0 then
    try
      repeat
        if (Info.Name = '.') or (Info.Name = '..') then
          Continue;
        if (Info.Attr and faDirectory) <> 0 then
          RemoveTree(IncludeTrailingPathDelimiter(ADir + Info.Name))
        else
          DeleteFile(ADir + Info.Name);
      until FindNext(Info) <> 0;
    finally
      FindClose(Info);
    end;
    RemoveDir(ADir);
  end;

begin
  FreeAndNil(F);
  StartupBookPath := '';
  OverrideDataDir(TestDataRoot);
  RemoveTree(FDir);
  // the form drives the global controller; leave it as the runner set it
  RestoreGlobalTheme;
end;

procedure TMainFormTest.StartsOnTheRecentPage;
begin
  AssertFalse(F.View.HasDoc);  AssertTrue(F.RecentList.Visible);
  AssertFalse('no book, no view', F.View.Visible);
  AssertFalse('no book, no scroll bar', F.ReadScroll.Visible);
  AssertEquals('TyReader', F.Caption);
end;

procedure TMainFormTest.OpensABook;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.View.HasDoc);   AssertFalse(F.RecentList.Visible);
  AssertEquals('book · TyReader', F.Caption);
  AssertTrue('the view is shown', F.View.Visible);
  AssertEquals('the title bar shows the form caption', 'book · TyReader', F.TitleBar.Caption);
  AssertEquals('the status names the book', 'book', F.StatusLabel.Caption);
end;

procedure TMainFormTest.MissingBookStaysOnTheRecentPage;
begin
  AssertFalse(F.OpenBookFile(FDir + 'nope.txt'));
  AssertTrue(F.RecentList.Visible);
  AssertTrue(F.StatusLabel.Caption <> '');
  AssertFalse(F.View.HasDoc);
end;

procedure TMainFormTest.RemembersThePlaceAcrossRuns;
var
  Pos: Integer;
begin
  F.OpenBookFile(FBook);  F.View.NextPage;  Pos := F.View.Position;
  AssertTrue('the page moved', Pos > 0);
  FreeAndNil(F);
  F := TMainForm.Create(nil);          // RestoreLastBook is on by default
  AssertTrue(F.View.HasDoc);
  AssertEquals(Pos, F.View.Position);
end;

{ A window shown at another size than the designed one lays the book out twice per launch:
  once at the designed size while the form is created, once at the real size. }
procedure TMainFormTest.PlaceSurvivesLaunchesAtAnotherSize;
var
  First, Launch: Integer;
  Long: UnicodeString;
  I: Integer;
begin
  // paragraphs of several lines, so a line start at one width is inside a line at another
  Long := '';
  for I := 1 to 200 do
    Long := Long + UnicodeString(Paragraph + Paragraph + Paragraph + Paragraph + Paragraph) + #10;
  WriteFile(FDir + 'long.txt', UTF8Encode(Long));
  AssertTrue(F.OpenBookFile(FDir + 'long.txt'));
  F.View.SetBounds(0, 0, 1800, 900);
  F.View.GotoProgress(0.37);
  F.View.NextPage;  F.View.NextPage;
  First := F.View.Position;
  FreeAndNil(F);
  for Launch := 1 to 5 do
  begin
    F := TMainForm.Create(nil);
    F.View.SetBounds(0, 0, 1800, 900);
    F.FormResize(F);
    AssertEquals('position after launch ' + IntToStr(Launch), First, F.View.Position);
    FreeAndNil(F);
  end;
end;

procedure TMainFormTest.DeletedLastBookDoesNotBlockStartup;
begin
  F.OpenBookFile(FBook);  FreeAndNil(F);  DeleteFile(FBook);
  F := TMainForm.Create(nil);
  AssertFalse(F.View.HasDoc);  AssertTrue(F.RecentList.Visible);
  AssertTrue('the reason is shown', F.StatusLabel.Caption <> '');
  AssertTrue('the missing file is marked',
    Pos(rsRecentFileMissing, F.RecentList.Items[0]) > 0);
end;

procedure TMainFormTest.ProgressControlsFollowTheView;
begin
  F.OpenBookFile(FBook);
  F.View.GotoEnd;
  AssertEquals(10000, F.ProgressTrack.Position);
  AssertEquals(10000, F.ReadScroll.Position);
  AssertEquals('100.00%', F.PercentLabel.Caption);
  F.Session.Flush;
  AssertEquals('the session follows', F.View.Position, F.Session.Book.Position);
end;

procedure TMainFormTest.ToggleModePersists;
begin
  F.actToggleMode.Execute;
  AssertEquals('dark', F.Settings.ThemeMode);
  AssertEquals('the controller follows', 'dark', TyDefaultController.Mode);
  AssertEquals('default', TyDefaultController.ThemeName);
  AssertEquals('the button offers the way back', 'sun', F.ModeButton.GlyphName);
  FreeAndNil(F);
  F := TMainForm.Create(nil);
  AssertEquals('dark', F.Settings.ThemeMode);
end;

procedure TMainFormTest.CloseBookReturnsToTheList;
begin
  F.OpenBookFile(FBook);  F.CloseBook;
  AssertFalse(F.View.HasDoc);  AssertEquals('TyReader', F.Caption);
  AssertEquals(1, F.RecentList.Count);
  AssertTrue(F.RecentList.Visible);
  AssertFalse(F.Session.IsOpen);
end;

procedure TMainFormTest.CorruptSettingsStillStart;   // settings.json contains '{{{'
begin
  AssertEquals(14, F.Settings.FontSize);
  AssertEquals(rsSettingsReset, F.StatusLabel.Caption);
end;

procedure TMainFormTest.CorruptLibraryIsReported;    // library.json contains '{{{'
begin
  AssertEquals(rsLibraryReset, F.StatusLabel.Caption);
end;

{ Never written while it cannot be read; merged into once it can. }
procedure TMainFormTest.UnreadableLibraryIsReported;
const
  Original = '{"books": [{"fingerprint": "1-abc", "path": "orig", "title": "orig"}]}';
var
  Lock: TFileStream;
  Text: string;
begin
  WriteFile(FDir + 'library.json', Original);
  Lock := TFileStream.Create(FDir + 'library.json', fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FDir + 'library.json') then
      Exit;   // nothing to test where the platform does not enforce the lock
    F := TMainForm.Create(nil);
    AssertEquals(rsLibraryUnreadable, F.StatusLabel.Caption);
    AssertTrue('a book still opens', F.OpenBookFile(FBook));
    F.View.NextPage;
    F.SaveTimerTimer(F.SaveTimer);   // a periodic save while the file is locked
  finally
    Lock.Free;
  end;
  AssertEquals('the file is left alone while unreadable', Original,
    Trim(ReadFileToString(FDir + 'library.json')));
  FreeAndNil(F);   // closing saves, now that the file can be read
  Text := ReadFileToString(FDir + 'library.json');
  AssertTrue('the record on disk is kept', Pos('"orig"', Text) > 0);
  AssertTrue('this run''s book is merged in', Pos('book.txt', Text) > 0);
end;

procedure TMainFormTest.DraggingTheTrackMovesTheView;
begin
  F.OpenBookFile(FBook);
  F.ProgressTrack.Position := 5000;
  AssertTrue('the view went to the middle', Abs(F.View.Progress - 0.5) < 0.01);
  F.ReadScroll.Position := 2500;
  AssertTrue('the scroll bar moves it too', Abs(F.View.Progress - 0.25) < 0.01);
  AssertEquals('the track follows the scroll bar', Round(F.View.Progress * 10000),
    F.ProgressTrack.Position);
end;

procedure TMainFormTest.ScrollBarFollowsTheSetting;
var
  S: TReaderSettings;
begin
  F.OpenBookFile(FBook);
  AssertTrue(F.ReadScroll.Visible);
  S := F.Settings;
  S.ShowScrollBar := False;
  F.ApplySettings(S);
  AssertFalse(F.ReadScroll.Visible);
  S.ShowScrollBar := True;
  F.ApplySettings(S);
  AssertTrue(F.ReadScroll.Visible);
  F.CloseBook;
  AssertFalse('no book, no scroll bar', F.ReadScroll.Visible);
end;

procedure TMainFormTest.EncodingMenuFollowsTheBook;
begin
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertFalse('no book, no encodings', F.EncodingMenu.Enabled);
  F.OpenBookFile(FBook);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertTrue(F.EncodingMenu.Enabled);
  AssertEquals(6, F.EncodingMenu.Count);
  AssertTrue('auto is ticked', F.EncAuto.Checked);
  AssertFalse(F.EncGBK.Checked);
end;

procedure TMainFormTest.ChangingTheEncodingReloads;
begin
  F.OpenBookFile(FBook);
  F.View.GotoProgress(0.5);
  F.EncGBK.Click;
  AssertEquals('gbk', F.Session.Book.Encoding);
  AssertTrue('a document is shown', F.View.HasDoc);
  AssertTrue('the place is kept', Abs(F.View.Progress - 0.5) < 0.05);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertTrue(F.EncGBK.Checked);
  AssertFalse(F.EncAuto.Checked);
end;

{ A failed re-encode leaves the view on the book, at its place. }
procedure TMainFormTest.FailedEncodingChangeKeepsTheView;
var
  Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoProgress(0.4);
  Before := F.View.Position;
  DeleteFile(FBook);
  F.EncGBK.Click;
  AssertTrue('the view still shows the book', F.View.HasDoc);
  AssertEquals('at its place', Before, F.View.Position);
  AssertTrue('the reason is shown', F.StatusLabel.Caption <> '');
end;

{ A failed open leaves the book being read on screen, at its place. }
procedure TMainFormTest.FailedOpenKeepsTheBookOnScreen;
var
  Error: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertFalse('a folder is no book', F.OpenBookFile(FDir));
  AssertTrue('the view still shows the book', F.View.HasDoc);
  AssertEquals('at its place', 5000, F.View.Position);
  AssertTrue('on the reading page', F.View.Visible);
  AssertFalse(F.RecentList.Visible);
  AssertEquals('the caption still names the book', 'book · TyReader', F.Caption);
  // a failed open changes nothing, so asking again gives the same reason
  AssertFalse(F.Session.Open(ExpandFileName(FDir), Now, Error));
  AssertTrue(Error <> '');
  AssertEquals('the status is the reason', Error, F.StatusLabel.Caption);
end;

procedure TMainFormTest.DestroyStopsTimersFirst;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.FormDestroy(F);   // what freeing the form runs first
  AssertFalse('save timer stopped', F.SaveTimer.Enabled);
  AssertFalse('clock stopped', F.ClockTimer.Enabled);
  AssertFalse('the view no longer reports resizes', Assigned(F.View.OnResize));
  AssertFalse('nor moves', Assigned(F.View.OnPositionChanged));
end;

{ An .lfm that streams a position would call these before FormCreate made the view. }
procedure TMainFormTest.HandlersWithoutAViewDoNothing;
var
  G: TMainForm;
  Pos: Integer;
begin
  G := TMainForm.CreateNew(nil);
  try
    AssertNull(G.View);
    G.ProgressTrackChange(nil);
    G.ReadScrollChange(nil);
    Pos := 0;
    G.ReadScrollScroll(nil, scLineDown, Pos);
  finally
    G.Free;
  end;
end;

procedure TMainFormTest.EmptyLibraryShowsAHint;
begin
  AssertEquals(1, F.RecentList.Count);
  AssertEquals(rsRecentEmpty, F.RecentList.Items[0]);
end;

procedure TMainFormTest.DeleteKeyRemovesTheOpenBook;
var
  Key: Word;
begin
  F.OpenBookFile(FBook);
  F.CloseBook;
  AssertEquals(1, F.RecentList.Count);
  // the list still holds the book's row while it is open again
  F.OpenBookFile(FBook);
  F.RecentList.ItemIndex := 0;
  Key := VK_DELETE;
  F.RecentListKeyDown(F.RecentList, Key, []);
  AssertFalse('the open book was closed first', F.Session.IsOpen);
  AssertFalse(F.View.HasDoc);
  AssertEquals(rsRecentEmpty, F.RecentList.Items[0]);
end;

type
  TPanelAccess = class(TTyPanel);
  TLabelAccess = class(TTyLabel);
  TTrackAccess = class(TTyTrackBar);
  TScrollAccess = class(TTyScrollBar);
  TListAccess = class(TTyListBox);
  TButtonAccess = class(TTyCustomButton);
  TBarAccess = class(TTyTitleBar);

procedure TMainFormTest.WritesWindowSample;

  procedure RenderTree(ACanvas: TCanvas; AControl: TControl; AX, AY: Integer);
  var
    R: TRect;
    I: Integer;
  begin
    if not AControl.Visible then
      Exit;
    R := Bounds(AX + AControl.Left, AY + AControl.Top, AControl.Width, AControl.Height);
    if AControl is TTyTitleBar then
      TBarAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyPanel then
      TPanelAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyLabel then
      TLabelAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyTrackBar then
      TTrackAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyScrollBar then
      TScrollAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyListBox then
      TListAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl is TTyCustomButton then
      TButtonAccess(AControl).RenderTo(ACanvas, R, 96)
    else if AControl = F.View then
      F.View.RenderTo(ACanvas, R, 96);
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
      Bmp.Canvas.Brush.Color := clFuchsia;
      Bmp.Canvas.FillRect(0, 0, Bmp.Width, Bmp.Height);
      for I := 0 to F.ControlCount - 1 do
        RenderTree(Bmp.Canvas, F.Controls[I], 0, 0);
      Png.Assign(Bmp);
      Png.SaveToFile(LookSampleDir + AName);
    finally
      Png.Free;
      Bmp.Free;
    end;
  end;

begin
  Save('window-recent-light.png');
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoProgress(0.234);
  Save('window-book-light.png');
  F.actToggleMode.Execute;
  Save('window-book-dark.png');
  AssertTrue(FileExists(LookSampleDir + 'window-book-dark.png'));
end;

procedure TMainFormTest.UnreadableSettingsAreNotOverwritten;
var
  S: TReaderSettings;
  Before: string;
  Lock: TFileStream;
begin
  S := DefaultSettings;
  S.FontSize := 20;
  S.ThemeMode := 'dark';
  SaveSettings(FDir + 'settings.json', S);
  Before := ReadFileToString(FDir + 'settings.json');
  Lock := TFileStream.Create(FDir + 'settings.json', fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FDir + 'settings.json') then
      Exit;   // nothing to test where the platform does not enforce the lock
    F := TMainForm.Create(nil);
    AssertEquals(rsSettingsUnreadable, F.StatusLabel.Caption);
    F.actToggleMode.Execute;
    FreeAndNil(F);
  finally
    Lock.Free;
  end;
  AssertEquals('the file is left alone', Before, ReadFileToString(FDir + 'settings.json'));
end;

procedure TMainFormTest.StartupBookPathIsOpened;
begin
  StartupBookPath := FBook;
  try
    F := TMainForm.Create(nil);
    AssertTrue(F.View.HasDoc);
    AssertEquals('book · TyReader', F.Caption);
  finally
    StartupBookPath := '';
  end;
end;

procedure TMainFormTest.RelativePathIsStoredAbsolute;
var
  Roundabout: string;
begin
  Roundabout := FDir + 'sub' + PathDelim + '..' + PathDelim + '.' + PathDelim + 'book.txt';
  AssertTrue(F.OpenBookFile(Roundabout));
  AssertEquals(ExpandFileName(Roundabout), F.Session.Book.Path);
  AssertEquals(FBook, F.Session.Book.Path);
end;

procedure TMainFormTest.LeavesTheGlobalThemeAsTheRunnerSetIt;
begin
  F.actToggleMode.Execute;
  AssertEquals('dark', TyDefaultController.Mode);
  FreeAndNil(F);
  RestoreGlobalTheme;
  AssertEquals('default', TyDefaultController.ThemeName);
  AssertEquals('light', TyDefaultController.Mode);
end;

initialization
  RegisterTest(TMainFormTest);

end.
