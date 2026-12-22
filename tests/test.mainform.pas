unit test.mainform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Math, Controls, StdCtrls, Graphics, LCLType, LMessages, Menus, Forms,
  ActnList, Dialogs, FileUtil,
  fpcunit, testregistry,
  tyControls.Controller, tyControls.Base, tyControls.Form, tyControls.ScrollBar, tyControls.ListBox,
  tyControls.Menu, tyControls.Dialogs.About,
  tyreader.paths, tyreader.jsonfile, tyreader.settings, tyreader.bookshelf, tyreader.search, tyreader.strings, tyreader.mainform,
  tyreader.commands, tyreader.view, tyreader.encoding, tyreader.formats, tyreader.session,
  tyreader.textdoc, tyreader.speech, tyreader.hanconv, tyreader.settingsform,
  tyreader.platform.speech, tyreader.platform.hotkey, tyreader.version,
  test.view, test.support, test.speech;

type
  TMainFormTest = class(TTestCase)
  private
    F: TMainForm;
    FDir: string;
    FBook: string;
    FAnswer: Boolean;     // what the confirmation stub says
    FAsked: string;       // the text it was last asked
    FAskCount: Integer;
    FInFront: Boolean;    // what the window-in-front stub says
    FCopied: string;      // what the clipboard stub was given last
    FCopyCount: Integer;
    FFake: TFakeSpeech;   // the speech engine of a form made by UseFakeSpeech; the form owns it
    FConfirmWaited: Boolean;   // auto turning waited while ConfirmWhileTurning was asked
    function Confirm(const AText: string): Boolean;
    function ConfirmWhileTurning(const AText: string): Boolean;
    function InFront: Boolean;
    procedure Copied(const AText: string);
    procedure WriteFile(const AName: string; const ABytes: RawByteString);
    function PressOnPage(AKey: Word; AShift: TShiftState): Word;
    procedure SetShortcuts(ACommand: TCommand; const AKeys: array of Word);
    function PageAfter(AFrom: Integer; ACommand: TCommand): Integer;
    procedure ClickPage(APercent: Integer; AOffset: Integer = 0);
    procedure TurnByClicks;
    procedure DragOver(A, B: Integer);
    { F made again with a fake speech engine (FFake) that has AVoices; unavailable without
      AAvailable. }
    procedure UseFakeSpeech(AAvailable: Boolean; const AVoices: array of string);
    { The engine is done with the chunk it was given, after a tick while it spoke: the reader
      goes on to the next one. }
    procedure SpeakNextChunk;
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
    procedure ScrollBarModes;
    procedure EncodingMenuFollowsTheBook;
    procedure ChangingTheEncodingReloads;
    procedure FailedEncodingChangeKeepsTheView;
    procedure FailedOpenKeepsTheBookOnScreen;
    procedure DestroyStopsTimersFirst;
    procedure HandlersWithoutAViewDoNothing;
    procedure EmptyLibraryShowsAHint;
    procedure DeleteKeyRemovesTheOpenBook;
    procedure RemovingABookAsksFirst;
    procedure DeleteKeyAsksToo;
    procedure RecentRightPressSelectsTheRow;
    procedure StartupWithABookDoesNotBuildTheList;
    procedure StartupBookHasTheKeys;
    procedure RecentPageHasTheKeys;
    procedure RecentListShowsAnotherCopysProgress;
    procedure DamagedLibraryOnTheRecentPageIsRewritten;
    procedure FormCloseSavesThePlace;
    procedure FindNextWithAChangedQuerySearchesAgain;
    procedure WritesWindowSample;
    procedure UnreadableSettingsAreNotOverwritten;
    procedure StartupBookPathIsOpened;
    procedure RelativePathIsStoredAbsolute;
    procedure LeavesTheGlobalThemeAsTheRunnerSetIt;
    procedure SidebarShowsTheTocOfTheOpenBook;
    procedure SidebarIsHiddenOnTheRecentPage;
    procedure ToggleSidebarPersists;
    procedure SidebarWidthPersists;
    procedure SideTabPersists;
    procedure ClickingAChapterGoesThere;
    procedure ChapterFollowsTheView;
    procedure TransientStatusReturnsToTheChapter;
    procedure BookWithoutChaptersShowsAHint;
    procedure TruncatedTocSaysSo;
    procedure EncodingChangeRebuildsTheToc;
    procedure ReadingTimeCountsOnlyWhileReading;
    procedure ReadTimeLabelFormats;
    procedure NewerLibraryIsReported;
    procedure DamagedLibraryIsReportedAfterASave;
    procedure SaveFailureIsANotice;
    procedure TwoNoticesAreJoined;
    procedure WritesSidebarSamples;
    procedure AddBookmarkListsIt;
    procedure AddingTwiceAtTheSamePlaceIsRefused;
    procedure BookmarksSurviveARestart;
    procedure ClickingABookmarkGoesThere;
    procedure RightPressSelectsTheRow;
    procedure RenameShowsTheNewName;
    procedure DeleteRemovesIt;
    procedure DeleteSelectsTheNeighbour;
    procedure BookmarksAreListedInPositionOrder;
    procedure JumpToPercent;
    procedure JumpToCharacter;
    procedure InvalidJumpSaysSo;
    procedure BookmarkCommandsNeedABook;
    procedure BookmarkSaveFailureIsANotice;
    procedure BookmarkKeysWork;
    procedure SidebarListsHavePadding;
    procedure DraggedSidebarIsClamped;
    procedure DismissedSaveFailureStaysDismissed;
    procedure SkippedSavesShowANotice;
    procedure WritesBookmarkSample;
    procedure FindGoesToTheFirstHitAfterThePlace;
    procedure FindNextWrapsAround;
    procedure FindPrevGoesBack;
    procedure SearchListsTheHits;
    procedure ClickingAHitGoesThere;
    procedure RegexToggleIsUsed;
    procedure BadRegexSaysSo;
    procedure NoHitsSaysSo;
    procedure ClosingTheBarClearsTheHighlight;
    procedure SwitchingBooksClearsTheSearch;
    procedure FailedOpenKeepsTheSearch;
    procedure EscapeInTheBoxClosesTheBar;
    procedure ShiftEnterInTheBoxGoesBack;
    procedure FindCommandsOpenTheBar;
    procedure SearchNeedsABook;
    procedure WritesFindSamples;
    procedure ApplyTocPatternRebuildsTheList;
    procedure TocPatternSurvivesARestart;
    procedure BadTocPatternChangesNothing;
    procedure TocRulesNeedABook;
    procedure EveryCommandHasAnAction;
    procedure ReadingKeysWorkOnThePage;
    procedure ModifiersAreNotIgnored;
    procedure ReadingKeysDoNotStealTheFindBox;
    procedure CustomShortcutIsUsed;
    procedure HintsFollowShortcuts;
    procedure DuplicateKeysAreResolved;
    procedure AutoTurnStartsAndStops;
    procedure AutoTurnEndSaysSo;
    procedure ClosingTheBookStopsAutoTurn;
    procedure MinimizePausesAutoTurn;
    procedure AutoTurnCountsAsReading;
    procedure AutoMovesAreNotUserActivity;
    procedure KeyAndWheelCountAsActivity;
    procedure FullScreenHidesTheBars;
    procedure TopEdgeShowsTheTitleBarAsAnOverlay;
    procedure OverlayHidesAfterTheMouseLeaves;
    procedure BottomAndLeftEdges;
    procedure PointerHidesAfterThreeSeconds;
    procedure EscClosesFindBarFirst;
    procedure FullScreenIsNotRestored;
    procedure RestoredBoundsAreStored;
    procedure ReadingColumnKeepsAMinimumWidth;
    procedure WritesFullScreenSample;
    procedure ClickRightTwoThirdsTurnsForward;
    procedure ClickLeftThirdTurnsBack;
    procedure ClickToTurnCanBeOff;
    procedure DragDoesNotTurn;
    procedure LongHoldDoesNotTurn;
    procedure ActivatingClickDoesNotTurn;
    procedure CtrlCCopiesTheTextMarked;
    procedure PageMenuActsOnTheTextMarked;
    procedure ShiftAndMarkedTextDoNotTurn;
    procedure ReadingAloudBeginsWherePointed;
    procedure TheLastPlaceIsKeptWhenAScrollIsCutOff;
    procedure SaveAsWritesUtf8;
    procedure SaveAsOverTheOpenBookKeepsThePlace;
    procedure SaveAsFailureIsANotice;
    procedure CopyAndSaveNeedABook;
    procedure SearchTabIsNotRemembered;
    procedure BookmarkGoneElsewhereLeavesTheList;
    procedure OpenThatRaisesKeepsTheBookOnScreen;
    procedure RecentFilesAreLookedForOnce;
    procedure SideListClicksGoToTheRowPressed;
    procedure StartupWithAFailedBookBuildsTheList;
    procedure TruncatedCountHasAPlus;
    procedure SearchWrappingToTheFirstHitSaysSo;
    procedure SearchShowsTheHourglass;
    procedure TypingKeysAreNoGlobalShortcuts;
    procedure AutoTurnLeavesAFadedScrollBarFaded;
    procedure AutoTurnLetsAShownScrollBarFade;
    procedure SidebarKeyInFullScreenUsesTheOverlay;
    procedure SearchInFullScreenLeavesTheSidebarSetting;
    procedure CloseWaitsLongerForTheLibrary;
    procedure CloseDoesNotWaitTwice;
    procedure SkippedSaveKeepsTheDismissedNotice;
    procedure SaveAsOffersANameOfItsOwn;
    procedure BadFormatBookSaysSo;
    procedure OpenDialogListsEveryFormat;
    procedure FixedEncodingBookHasNoEncodingMenu;
    procedure SpeakButtonSitsAfterAutoTurn;
    procedure PlatformEngineDecidesTheSpeechCommand;
    procedure SpeakReadsFromTheTopOfThePage;
    procedure SpeechTurnsThePages;
    procedure SpeechFollowsTheReader;
    procedure SpeechAndAutoTurnExcludeEachOther;
    procedure SwitchingTheTextStopsSpeech;
    procedure NoEngineNoSpeech;
    procedure SpeechEndSaysSo;
    procedure SilentEngineSaysSo;
    procedure SpeechCountsAsReading;
    procedure ClosingTheWindowStopsSpeech;
    procedure SpeechSettingsReachTheEngine;
    procedure ConvertingKeepsThePlace;
    procedure BookmarkExcerptsFollowTheConversion;
    procedure WritesSpeakingSample;
    procedure CloseToTrayKeepsTheBookOpen;
    procedure ReadingGoesOnInTheTray;
    procedure RealExitStopsEverythingBeforeTheSave;
    procedure ExitCommandIsARealExit;
    procedure EndOfSessionIsARealExit;
    procedure TrayIconFollowsTheSettings;
    procedure TrayMenuHasItsThreeCommands;
    procedure BossKeyHidesAndRestores;
    procedure BossKeyIsRegisteredAsTheSettingsSay;
    procedure TakenBossKeySaysSo;
    procedure BossKeyWaitsForTheDialog;
    procedure NoGlobalKeysNoBossKey;
    procedure PageMenuIsLikeTheOldOne;
    procedure RecentSubmenuFollowsTheLibrary;
    procedure BookmarkSubmenuGoesThere;
    procedure ReadingCommandItemShowsItsKey;
    procedure AboutShowsTheVersion;
    procedure LicenseTextComesFromTheFile;
    procedure RestReminderAfterTheHours;
    procedure WritesMenuSamples;
    procedure WritesAboutSample;
    procedure SaveAsOverAReadOnlyFileIsRefused;
    procedure DialogsPauseAutoTurn;
    procedure DragsPauseAutoTurn;
    procedure EdgesWaitForADialog;
    procedure SidebarKeyAtTheLeftEdgeWaitsForThePointer;
    procedure SpeechEngineWaitsForTheWindow;
    procedure ListeningCountsAsReadingAnywhere;
    procedure EndOfSessionWaitsLess;
    procedure BossKeyUsedByACommandIsNotRegistered;
  end;

{ The global theme the test runner sets up for the whole run; every test that lets a form
  touch it puts it back. }
procedure RestoreGlobalTheme;
{ The window as it would be on screen, laid out and drawn off-screen, into LookSampleDir + AName. }
procedure SaveWindowSample(AForm: TTyForm; const AName: string);

implementation

type
  { A global hot key that registers nothing: it says what it was asked, in Log, and holds a key
    unless Refuse (another program has it) or NotSupported. Press does what the key's press
    does. }
  TFakeHotKey = class(TGlobalHotKey)
  public
    NotSupported: Boolean;
    Refuse: Boolean;
    Held: Word;
    Log: string;   // 'register Ctrl+Q;unregister;'
    function Supported: Boolean; override;
    function Register(AShortCut: Word): Boolean; override;
    procedure Unregister; override;
    procedure Press;
  end;

  { The main form with a fake speech engine: NextFakeEngine, which it then owns; never the
    platform's. Every test of the suite makes this one but PlatformEngineDecidesTheSpeechCommand.
    Nor does it show or hide a window, put an icon in the tray or register a global key: it
    notes what it would have done (Events, WindowGone, TrayIconOn) and its hot key is a
    TFakeHotKey (NextFakeHotKey, else a new one). ModalOpen says FakeModal. }
  TSpeechMainForm = class(TMainForm)
  private
    FPendingEngine: TSpeechEngine;   // NextFakeEngine when the form was made, until asked for
  protected
    function CreateSpeechEngine: TSpeechEngine; override;
    function CreateGlobalHotKey(AOnFire: TNotifyEvent): TGlobalHotKey; override;
    procedure SetWindowShown(AShown: Boolean); override;
    procedure SetTrayIconShown(AShown: Boolean); override;
    function ModalOpen: Boolean; override;
    function PersistState: string; override;
    procedure ExecuteAboutDialog; override;
    function RunModal(ADialog: TCustomForm): Integer; override;
    function AskText(const ATitle, APrompt: string; var AValue: string): Boolean; override;
    function ChooseOpenFile(out AFileName: string): Boolean; override;
    function ChooseSaveFile(var AFileName: string): Boolean; override;
  public
    { 'ask paused;': the dialogs asked for, which none shows (each is
      cancelled), and whether auto turning waited while each was open. }
    DialogLog: string;
    EnginesMade: Integer;   // CreateSpeechEngine's calls
    AboutShown: Integer;   // ExecuteAboutDialog's calls; what the dialog had, the last time:
    AboutAppName, AboutVersion, AboutDescription, AboutLicense, AboutLicenseText: string;
    AboutCopyright, AboutHomepage: string;
    Events: string;        // 'hide;tray on;save;' in the order they happened
    WindowGone: Boolean;   // the window was hidden and not shown since
    TrayIconOn: Boolean;
    FakeModal: Boolean;
    RunningAtSave: string; // the timers (and auto turning, reading aloud) going at the last save
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
    function SettingsDialog: TSettingsForm;
    function FakeHotKey: TFakeHotKey;
    { Auto turning, on, moves the page in a long step: False; it waits (paused): True. }
    function AutoTurnWaits: Boolean;
    procedure NoteDialog(const AName: string);
  end;

var
  NextFakeEngine: TFakeSpeech = nil;
  NextFakeHotKey: TFakeHotKey = nil;

function TFakeHotKey.Supported: Boolean;
begin
  Result := not NotSupported;
end;

function TFakeHotKey.Register(AShortCut: Word): Boolean;
begin
  Unregister;
  Log := Log + 'register ' + ShortcutToText(AShortCut) + ';';
  Result := Supported and not Refuse and (AShortCut and $FF <> 0);
  if Result then
    Held := AShortCut;
end;

procedure TFakeHotKey.Unregister;
begin
  if Held = 0 then
    Exit;
  Log := Log + 'unregister;';
  Held := 0;
end;

procedure TFakeHotKey.Press;
begin
  Fire;
end;

{ The engine is made when the window first shows, or when speech needs it: the one the test
  made before the form is kept until then. }
constructor TSpeechMainForm.Create(TheOwner: TComponent);
begin
  FPendingEngine := NextFakeEngine;
  NextFakeEngine := nil;
  inherited Create(TheOwner);
end;

destructor TSpeechMainForm.Destroy;
begin
  FreeAndNil(FPendingEngine);   // never asked for
  inherited Destroy;
end;

function TSpeechMainForm.CreateSpeechEngine: TSpeechEngine;
begin
  Inc(EnginesMade);
  Result := FPendingEngine;
  FPendingEngine := nil;
  if Result = nil then
    Result := TFakeSpeech.Create;
end;

function TSpeechMainForm.CreateGlobalHotKey(AOnFire: TNotifyEvent): TGlobalHotKey;
begin
  // one the test made before the form has no event: the test calls BossKeyPressed itself
  Result := NextFakeHotKey;
  NextFakeHotKey := nil;
  if Result = nil then
    Result := TFakeHotKey.Create(AOnFire);
end;

procedure TSpeechMainForm.SetWindowShown(AShown: Boolean);
begin
  WindowGone := not AShown;
  if AShown then
    Events := Events + 'show;'
  else
    Events := Events + 'hide;';
end;

procedure TSpeechMainForm.SetTrayIconShown(AShown: Boolean);
begin
  TrayIconOn := AShown;
  if AShown then
    Events := Events + 'tray on;'
  else
    Events := Events + 'tray off;';
end;

function TSpeechMainForm.ModalOpen: Boolean;
begin
  Result := FakeModal;
end;

function TSpeechMainForm.PersistState: string;
begin
  Events := Events + 'save;';
  RunningAtSave := '';
  if SaveTimer.Enabled then RunningAtSave := RunningAtSave + 'SaveTimer ';
  if ClockTimer.Enabled then RunningAtSave := RunningAtSave + 'ClockTimer ';
  if EdgeTimer.Enabled then RunningAtSave := RunningAtSave + 'EdgeTimer ';
  if StatusTimer.Enabled then RunningAtSave := RunningAtSave + 'StatusTimer ';
  if SpeechTimer.Enabled then RunningAtSave := RunningAtSave + 'SpeechTimer ';
  if (View <> nil) and View.AutoTurning then RunningAtSave := RunningAtSave + 'auto turning ';
  if (Speech <> nil) and Speech.Active then RunningAtSave := RunningAtSave + 'reading aloud ';
  Result := inherited PersistState;
end;

function TSpeechMainForm.AutoTurnWaits: Boolean;
var
  Before: Integer;
begin
  Before := View.Position;
  View.AutoTurnStep(100000);
  Result := View.Position = Before;
end;

procedure TSpeechMainForm.NoteDialog(const AName: string);
begin
  if AutoTurnWaits then
    DialogLog := DialogLog + AName + ' paused;'
  else
    DialogLog := DialogLog + AName + ' running;';
end;

function TSpeechMainForm.RunModal(ADialog: TCustomForm): Integer;
begin
  NoteDialog(ADialog.ClassName);
  Result := mrCancel;
end;

function TSpeechMainForm.AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
begin
  NoteDialog('ask');
  Result := False;
end;

function TSpeechMainForm.ChooseOpenFile(out AFileName: string): Boolean;
begin
  NoteDialog('open');
  AFileName := '';
  Result := False;
end;

function TSpeechMainForm.ChooseSaveFile(var AFileName: string): Boolean;
begin
  NoteDialog('save');
  Result := False;
end;

procedure TSpeechMainForm.ExecuteAboutDialog;
begin
  NoteDialog('about');
  Inc(AboutShown);
  AboutAppName := AboutDialog.AppName;
  AboutVersion := AboutDialog.Version;
  AboutDescription := AboutDialog.Description;
  AboutLicense := AboutDialog.License;
  AboutLicenseText := AboutDialog.LicenseText;
  AboutCopyright := AboutDialog.Copyright;
  AboutHomepage := AboutDialog.Homepage;
end;

function TSpeechMainForm.FakeHotKey: TFakeHotKey;
begin
  Result := GlobalHotKey as TFakeHotKey;
end;

{ The part of actSettings before ShowModal. }
function TSpeechMainForm.SettingsDialog: TSettingsForm;
begin
  Result := CreateSettingsDialog;
end;

const
  ParagraphHead = '　　第';
  ParagraphMark = '段';
  Paragraph ='　　雨是从傍晚开始下的。起初只是零星的几点，打在青石板上，洇出一个个铜钱大小的深色圆斑；' +
    '到了掌灯时分，便连成了线，顺着屋檐淌下来，在门前积成一汪浅浅的水。';
  ChapterEvery = 30;   // paragraphs per chapter

{ The heading line of chapter AN, as the TOC lists it. }
function ChapterLine(AN: Integer): UnicodeString;
begin
  Result := '第' + UnicodeString(IntToStr(AN)) + '章　夜行';
end;

{ UTF-8 bytes of a book of AParagraphs paragraphs. With AChapters a chapter heading comes
  every ChapterEvery paragraphs, the first after a short preface, so the start of the book
  is in no chapter: 300 paragraphs hold 10 chapters. }
function BookText(AParagraphs: Integer; AChapters: Boolean = True): RawByteString;
var
  I: Integer;
  Text: UnicodeString;
begin
  Text := '';
  for I := 1 to AParagraphs do
  begin
    if AChapters and (I mod ChapterEvery = ChapterEvery div 2) then
      Text := Text + ChapterLine(I div ChapterEvery + 1) + #10;
    Text := Text + ParagraphHead + UnicodeString(IntToStr(I)) + ParagraphMark + Paragraph + #10;
  end;
  Result := UTF8Encode(Text);
end;

procedure RestoreGlobalTheme;
begin
  TyDefaultController.Mode := 'light';
end;

{ The formats an empty recent list names: every one the reader opens (review M5). }
function BookFormatsText: string;
begin
  Result := Format(rsListJoin, [Format(rsListJoin, ['TXT', 'UMD']), 'EPUB']);
end;

{ The rows an empty recent list and an empty bookmark list show with the default shortcuts. }
function RecentEmptyRow: string;
begin
  Result := Format(rsRecentEmpty, [BookFormatsText, 'Ctrl+O']);
end;

function BookmarksEmptyRow: string;
begin
  Result := Format(rsBookmarksEmpty, ['Ctrl+B']);
end;

function TMainFormTest.Confirm(const AText: string): Boolean;
begin
  FAsked := AText;
  Inc(FAskCount);
  Result := FAnswer;
end;

function TMainFormTest.ConfirmWhileTurning(const AText: string): Boolean;
begin
  FConfirmWaited := (F as TSpeechMainForm).AutoTurnWaits;
  Result := False;
end;

function TMainFormTest.InFront: Boolean;
begin
  Result := FInFront;
end;

procedure TMainFormTest.Copied(const AText: string);
begin
  FCopied := AText;
  Inc(FCopyCount);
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

{ A key pressed while the page has the focus: what the view's OnKeyDown gets. The key that is
  left: 0 when it was taken. }
function TMainFormTest.PressOnPage(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  F.View.OnKeyDown(F.View, Result, AShift);
end;

{ The settings with AKeys as ACommand's shortcuts, applied as the settings dialog applies them. }
procedure TMainFormTest.SetShortcuts(ACommand: TCommand; const AKeys: array of Word);
var
  S: TReaderSettings;
  I: Integer;
begin
  S := F.Settings;
  S.Shortcuts[ACommand] := nil;   // a new list: the form's own is shared with the copy
  SetLength(S.Shortcuts[ACommand], Length(AKeys));
  for I := 0 to High(AKeys) do
    S.Shortcuts[ACommand][I] := AKeys[I];
  F.ApplySettings(S);
end;

{ Where the view's own move for ACommand (a page or a paragraph on) goes from AFrom; the view
  is left at AFrom. }
function TMainFormTest.PageAfter(AFrom: Integer; ACommand: TCommand): Integer;
begin
  F.View.GotoPos(AFrom);
  case ACommand of
    cmNextLine: F.View.NextLine;
    cmPrevLine: F.View.PrevLine;
    cmNextPage: F.View.NextPage;
    cmPrevPage: F.View.PrevPage;
    cmNextParagraph: F.View.NextParagraph;
  else
    Fail('not a move');
  end;
  Result := F.View.Position;
  F.View.GotoPos(AFrom);
  AssertTrue('the move moves', Result <> F.View.Position);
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
  if (TestName = 'CorruptSettingsStillStart') or (TestName = 'TwoNoticesAreJoined') then
    WriteFile(FDir + 'settings.json', '{{{');
  if (TestName = 'CorruptLibraryIsReported') or (TestName = 'TwoNoticesAreJoined') then
    WriteFile(FDir + 'library.json', '{{{');
  if TestName = 'NewerLibraryIsReported' then
    WriteFile(FDir + 'library.json', '{"version": 99, "books": []}');
  if (TestName <> 'UnreadableLibraryIsReported') and
    (TestName <> 'UnreadableSettingsAreNotOverwritten') and
    (TestName <> 'StartupBookPathIsOpened') and
    (TestName <> 'StartupWithABookDoesNotBuildTheList') and
    (TestName <> 'StartupBookHasTheKeys') and
    (TestName <> 'StartupWithAFailedBookBuildsTheList') then
    F := TSpeechMainForm.Create(nil);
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
  AssertEquals('the reason, with the file', Format(rsFileMissing, ['nope.txt']),
    F.StatusLabel.Caption);
  AssertFalse(F.View.HasDoc);
end;

procedure TMainFormTest.RemembersThePlaceAcrossRuns;
var
  Pos: Integer;
begin
  F.OpenBookFile(FBook);  F.View.NextPage;  Pos := F.View.Position;
  AssertTrue('the page moved', Pos > 0);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);          // RestoreLastBook is on by default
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
    F := TSpeechMainForm.Create(nil);
    F.View.SetBounds(0, 0, 1800, 900);
    F.FormResize(F);
    AssertEquals('position after launch ' + IntToStr(Launch), First, F.View.Position);
    FreeAndNil(F);
  end;
end;

procedure TMainFormTest.DeletedLastBookDoesNotBlockStartup;
begin
  F.OpenBookFile(FBook);  FreeAndNil(F);  DeleteFile(FBook);
  F := TSpeechMainForm.Create(nil);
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
  F := TSpeechMainForm.Create(nil);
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
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(rsSettingsReset, F.NoticeBar.Message);
end;

procedure TMainFormTest.CorruptLibraryIsReported;    // library.json contains '{{{'
begin
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(rsLibraryReset, F.NoticeBar.Message);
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
    F := TSpeechMainForm.Create(nil);
    AssertTrue('a notice', F.NoticeBar.Visible);
    AssertEquals(rsLibraryUnreadable, F.NoticeBar.Message);
    // final review Minor 5: every later save tries again, as the skipped-save notice says
    AssertEquals('it does not say the place is lost', 0, Pos('不会保存', F.NoticeBar.Message));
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

{ Phase-3 Task 8: replaces phase 1's ScrollBarFollowsTheSetting, which knew 'hidden' and shown. }
procedure TMainFormTest.ScrollBarModes;
var
  Width: Integer;

  procedure Mode(const AMode: string);
  var
    S: TReaderSettings;
  begin
    S := F.Settings;
    S.ScrollBarMode := AMode;
    F.ApplySettings(S);
  end;

begin
  AssertFalse('no book, no scroll bar', F.ReadScroll.Visible);
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('the default', 'auto', F.Settings.ScrollBarMode);
  AssertTrue('auto: shown', F.ReadScroll.Visible);
  AssertTrue('auto: fades while idle', F.ReadScroll.AutoHide = sbahAuto);
  Width := F.ReadScroll.Width;
  Mode('always');
  AssertTrue('always: shown', F.ReadScroll.Visible);
  AssertTrue('always: never fades', F.ReadScroll.AutoHide = sbahNever);
  AssertEquals('the same width either way: nothing moves', Width, F.ReadScroll.Width);
  Mode('hidden');
  AssertFalse('hidden', F.ReadScroll.Visible);
  Mode('auto');
  AssertTrue(F.ReadScroll.Visible);
  AssertTrue(F.ReadScroll.AutoHide = sbahAuto);
  AssertEquals(Width, F.ReadScroll.Width);
  F.CloseBook;
  AssertFalse('closed: no scroll bar', F.ReadScroll.Visible);
  Mode('always');
  AssertFalse('no book: not even always', F.ReadScroll.Visible);
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue('a book opened with always', F.ReadScroll.Visible);
  AssertTrue(F.ReadScroll.AutoHide = sbahNever);
  Mode('hidden');
  F.CloseBook;
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse('a book opened with hidden', F.ReadScroll.Visible);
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
  Error: TSessionError;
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
  AssertTrue('no file by that name', Error = seMissing);
  AssertEquals('the status is the reason',
    Format(rsFileMissing, [ExtractFileName(ExcludeTrailingPathDelimiter(FDir))]),
    F.StatusLabel.Caption);
end;

procedure TMainFormTest.DestroyStopsTimersFirst;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.ShowStatus('x');
  AssertTrue('a message is showing', F.StatusTimer.Enabled);
  F.actAutoTurn.Execute;
  AssertTrue('the view''s own timer runs', F.View.AutoTurning);
  F.SetFullScreen(True);
  AssertTrue('the edge timer runs', F.EdgeTimer.Enabled);
  F.FormDestroy(F);   // what freeing the form runs first
  AssertFalse('save timer stopped', F.SaveTimer.Enabled);
  AssertFalse('clock stopped', F.ClockTimer.Enabled);
  AssertFalse('status timer stopped', F.StatusTimer.Enabled);
  AssertFalse('edge timer stopped', F.EdgeTimer.Enabled);
  AssertFalse('auto turning stopped', F.View.AutoTurning);
  AssertFalse('the view no longer reports resizes', Assigned(F.View.OnResize));
  AssertFalse('nor moves', Assigned(F.View.OnPositionChanged));
  AssertFalse('nor the end of auto turning', Assigned(F.View.OnAutoTurnStopped));
  AssertFalse('nor the pointer', Assigned(F.View.OnMouseMove));
  AssertFalse('nor the clicks', Assigned(F.View.OnMouseDown) or Assigned(F.View.OnMouseUp));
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
    G.WindowStateChanged(wsMinimized);
    G.WindowStateChanged(wsNormal);
    G.WindowStateChanged(wsFullScreen);
    G.FormResize(nil);
    G.EdgeTick(Point(0, 0), Now);
  finally
    G.Free;
  end;
end;

procedure TMainFormTest.EmptyLibraryShowsAHint;
begin
  AssertEquals(1, F.RecentList.Count);
  AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
  AssertTrue('names every format', (Pos('TXT', F.RecentList.Items[0]) > 0)
    and (Pos('UMD', F.RecentList.Items[0]) > 0) and (Pos('EPUB', F.RecentList.Items[0]) > 0));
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
  F.OnConfirm := @Confirm;
  FAnswer := True;
  F.RecentList.ItemIndex := 0;
  Key := VK_DELETE;
  F.RecentListKeyDown(F.RecentList, Key, []);
  AssertFalse('the open book was closed first', F.Session.IsOpen);
  AssertFalse(F.View.HasDoc);
  AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
end;

procedure TMainFormTest.RemovingABookAsksFirst;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(1000);  F.AddBookmarkHere;
  F.View.GotoPos(5000);  F.AddBookmarkHere;
  F.CloseBook;
  F.OnConfirm := @Confirm;
  F.RecentList.ItemIndex := 0;
  FAnswer := False;
  F.MenuRecentRemove.Click;
  AssertEquals(1, FAskCount);
  AssertEquals(Format(rsRemoveBookConfirm, ['book', 2]), FAsked);
  AssertEquals('a no changes nothing', 1, F.RecentList.Count);
  AssertTrue(F.RecentList.Items[0] <> RecentEmptyRow);
  FAnswer := True;
  F.MenuRecentRemove.Click;
  AssertEquals(2, FAskCount);
  AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
end;

procedure TMainFormTest.DeleteKeyAsksToo;
var
  Key: Word;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  F.OnConfirm := @Confirm;
  F.RecentList.ItemIndex := 0;
  FAnswer := False;
  Key := VK_DELETE;
  F.RecentListKeyDown(F.RecentList, Key, []);
  AssertEquals(1, FAskCount);
  AssertEquals(Format(rsRemoveBookConfirm, ['book', 0]), FAsked);
  AssertTrue('still listed', F.RecentList.Items[0] <> RecentEmptyRow);
  FAnswer := True;
  Key := VK_DELETE;
  F.RecentListKeyDown(F.RecentList, Key, []);
  AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
end;

procedure TMainFormTest.RecentRightPressSelectsTheRow;
var
  R: TRect;
  Row: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  WriteFile(FDir + 'second.txt', BookText(100));
  AssertTrue(F.OpenBookFile(FDir + 'second.txt'));
  F.CloseBook;
  AssertEquals(2, F.RecentList.Count);
  AssertTrue(F.RecentList.PopupMenu = F.RecentMenu);
  Row := Ord(Pos('book', F.RecentList.Items[0]) <> 1);   // the row of 'book', either way round
  F.RecentList.ItemIndex := 1 - Row;
  R := F.RecentList.ItemRect(Row);
  F.RecentListMouseDown(F.RecentList, mbRight, [ssRight], (R.Left + R.Right) div 2,
    (R.Top + R.Bottom) div 2);
  AssertEquals('the row pointed at', Row, F.RecentList.ItemIndex);
  F.MenuRecentOpen.Click;
  AssertTrue(F.Session.IsOpen);
  AssertEquals('book', F.Session.Book.Title);
end;

procedure TMainFormTest.StartupWithABookDoesNotBuildTheList;
begin
  StartupBookPath := FBook;
  try
    F := TSpeechMainForm.Create(nil);
    AssertTrue(F.View.HasDoc);
    AssertEquals(0, F.RecentRefreshes);
    F.CloseBook;
    AssertEquals('built when the page is shown', 1, F.RecentRefreshes);
  finally
    StartupBookPath := '';
  end;
end;

{ Final review I2: the window is not shown yet when the start-up book opens, so the view
  cannot take the focus then; it must be the control the window focuses when it shows, not
  the first tab stop (the chapter list in the sidebar). }
procedure TMainFormTest.StartupBookHasTheKeys;
begin
  StartupBookPath := FBook;
  try
    F := TSpeechMainForm.Create(nil);
    AssertTrue(F.View.HasDoc);
    AssertTrue('the sidebar shows', F.SidePanel.Visible);
    AssertTrue('the page has the keys', F.ActiveControl = F.View);
  finally
    StartupBookPath := '';
  end;
end;

procedure TMainFormTest.RecentPageHasTheKeys;
begin
  AssertTrue(F.RecentList.Visible);
  AssertTrue('the recent list has the keys', F.ActiveControl = F.RecentList);
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue('then the page', F.ActiveControl = F.View);
  F.CloseBook;
  AssertTrue('then the recent list again', F.ActiveControl = F.RecentList);
end;

procedure TMainFormTest.RecentListShowsAnotherCopysProgress;
var
  Other: TLibrary;
  Rec: TBookRecord;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  AssertTrue(Pos('0%', F.RecentList.Items[0]) > 0);
  Other := TLibrary.Create(LibraryFileName);
  try
    Rec := Other.Recent(1)[0];
    Other.SetPlace(Rec, 5000, 10000, '');
    Other.Save;
  finally
    Other.Free;
  end;
  F.OnActivate(F);
  AssertTrue(F.RecentList.Items[0], Pos('50%', F.RecentList.Items[0]) > 0);
end;

{ Final review I1, the reviewer's probe: the recent page's reload finds the library damaged
  and sets it aside. The notice says so, and the library this window holds is written back
  by the time the program ends, so the next start finds the book and its bookmark. }
procedure TMainFormTest.DamagedLibraryOnTheRecentPageIsRewritten;
var
  Other: TLibrary;
  Rec: TBookRecord;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  F.CloseBook;
  AssertTrue('the recent page', F.RecentList.Visible);
  AssertFalse('nothing to say yet', F.NoticeBar.Visible);
  WriteFile(LibraryFileName, '{{{');
  F.OnActivate(F);
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(rsLibrarySetAside, F.NoticeBar.Message);
  FreeAndNil(F);   // the end of the program
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals('the book', 1, Other.Count);
    Rec := Other.Recent(1)[0];
    AssertEquals('book', Rec.Title);
    AssertEquals('its bookmark', 1, Length(Other.Bookmarks(Rec)));
  finally
    Other.Free;
  end;
end;

procedure TMainFormTest.FormCloseSavesThePlace;
var
  Act: TCloseAction;
  Other: TLibrary;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  Act := caHide;
  F.OnClose(F, Act);
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals(7000, Other.Recent(1)[0].Position);
  finally
    Other.Free;
  end;
end;

{ F3 with the box changed since the last search searches the box's text, not the old hits. }
procedure TMainFormTest.FindNextWithAChangedQuerySearchesAgain;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(300, Length(F.SearchHits));
  F.FindBox.Text := '第1[0-9]段';
  F.RegexButton.Down := True;
  F.actFindNext.Execute;
  AssertEquals(10, Length(F.SearchHits));
  F.FindBox.Text := '第2[0-9]段';
  F.actFindPrev.Execute;
  AssertEquals(10, Length(F.SearchHits));
end;

type
  TWinControlAccess = class(TWinControl);
  TCustomControlAccess = class(TCustomControl);
  TGraphicControlAccess = class(TGraphicControl);

{ What the align engine does once a window is shown. A form that is never shown is never laid
  out, so the samples lay it out themselves, each parent before its children. }
procedure LayOut(AControl: TWinControl);
var
  R: TRect;
  I: Integer;
begin
  R := TWinControlAccess(AControl).GetLogicalClientRect;
  TWinControlAccess(AControl).AlignControls(nil, R);
  for I := 0 to AControl.ControlCount - 1 do
    if AControl.Controls[I] is TWinControl then
      LayOut(TWinControl(AControl.Controls[I]));
end;

{ AControl drawn by its own Paint over what is already at R on ACanvas: Paint goes to a layer
  holding that part of ACanvas, as a window keeps its parent's pixels under a control that
  leaves them, and the layer goes back. Every TyControls control paints through its RenderTo
  there, so no control class has to be named here. }
procedure PaintControl(ACanvas: TCanvas; AControl: TControl; const R: TRect);
var
  Layer: TBitmap;
  W, H: Integer;
begin
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then
    Exit;
  Layer := TBitmap.Create;
  try
    Layer.PixelFormat := pf24bit;
    Layer.SetSize(W, H);
    Layer.Canvas.CopyRect(Rect(0, 0, W, H), ACanvas, R);
    if AControl is TCustomControl then
      TCustomControlAccess(AControl).PaintWindow(Layer.Canvas.Handle)
    else
    begin
      TGraphicControlAccess(AControl).Canvas.Handle := Layer.Canvas.Handle;
      try
        TGraphicControlAccess(AControl).Paint;
      finally
        TGraphicControlAccess(AControl).Canvas.Handle := 0;
      end;
    end;
    ACanvas.Draw(R.Left, R.Top, Layer);
  finally
    Layer.Free;
  end;
end;

{ AControl and what is on it, at (AX, AY) + its place in its parent. }
procedure RenderTree(ACanvas: TCanvas; AControl: TControl; AX, AY: Integer);
var
  R: TRect;
  I: Integer;
begin
  if not AControl.Visible then
    Exit;
  R := Bounds(AX + AControl.Left, AY + AControl.Top, AControl.Width, AControl.Height);
  if (AControl is TTyCustomControl) or (AControl is TTyGraphicControl) then
    PaintControl(ACanvas, AControl, R);
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      RenderTree(ACanvas, TWinControl(AControl).Controls[I], R.Left, R.Top);
end;

procedure SaveWindowSample(AForm: TTyForm; const AName: string);
var
  Bmp: TBitmap;
  Png: TPortableNetworkGraphic;
  I: Integer;
begin
  LayOut(AForm);
  Bmp := TBitmap.Create;
  Png := TPortableNetworkGraphic.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(AForm.ClientWidth, AForm.ClientHeight);
    AForm.RenderBackgroundTo(Bmp.Canvas, Rect(0, 0, Bmp.Width, Bmp.Height));
    for I := 0 to AForm.ControlCount - 1 do
      RenderTree(Bmp.Canvas, AForm.Controls[I], 0, 0);
    Png.Assign(Bmp);
    Png.SaveToFile(LookSampleDir + AName);
  finally
    Png.Free;
    Bmp.Free;
  end;
end;

procedure TMainFormTest.WritesWindowSample;
begin
  SaveWindowSample(F, 'window-recent-light.png');
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoProgress(0.234);
  SaveWindowSample(F, 'window-book-light.png');
  F.actToggleMode.Execute;
  SaveWindowSample(F, 'window-book-dark.png');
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
    F := TSpeechMainForm.Create(nil);
    AssertTrue('a notice', F.NoticeBar.Visible);
    AssertEquals(rsSettingsUnreadable, F.NoticeBar.Message);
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
    F := TSpeechMainForm.Create(nil);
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

procedure TMainFormTest.SidebarShowsTheTocOfTheOpenBook;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.SidePanel.Visible);
  AssertTrue(F.SideSplitter.Visible);
  AssertEquals(3, F.SideTabs.Tabs.Count);
  AssertEquals('the chapters tab', 0, F.SideTabs.TabIndex);
  AssertTrue(F.TocList.Visible);
  AssertFalse(F.BookmarkList.Visible);
  AssertFalse(F.SearchList.Visible);
  AssertEquals(10, F.TocList.Count);
  AssertEquals(UTF8Encode(ChapterLine(1)), F.TocList.Items[0]);
  AssertEquals(UTF8Encode(ChapterLine(10)), F.TocList.Items[9]);
end;

procedure TMainFormTest.SidebarIsHiddenOnTheRecentPage;
begin
  AssertFalse(F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertTrue('the setting stays on', F.Settings.SidebarVisible);
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.SidePanel.Visible);
  F.CloseBook;
  AssertFalse(F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertEquals('no book, no chapters', 0, F.TocList.Count);
end;

procedure TMainFormTest.ToggleSidebarPersists;
begin
  AssertEquals('Ctrl+T', ShortCut(VK_T, [ssCtrl]), F.actToggleSidebar.ShortCut);
  AssertTrue('the title bar button', F.SidebarButton.Action = F.actToggleSidebar);
  AssertTrue('the view menu', F.MenuToggleSidebar.Action = F.actToggleSidebar);
  AssertTrue(F.actToggleSidebar.Checked);
  AssertTrue(F.OpenBookFile(FBook));
  F.actToggleSidebar.Execute;
  AssertFalse(F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertFalse(F.actToggleSidebar.Checked);
  AssertFalse(F.Settings.SidebarVisible);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);   // opens the book again
  AssertTrue(F.View.HasDoc);
  AssertFalse('still hidden', F.SidePanel.Visible);
  AssertFalse(F.actToggleSidebar.Checked);
  F.actToggleSidebar.Execute;
  AssertTrue(F.SidePanel.Visible);
  AssertTrue(F.SideSplitter.Visible);
end;

procedure TMainFormTest.SidebarWidthPersists;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('the designed width', 260, F.SidePanel.Width);
  F.SidePanel.Width := 320;
  F.SideSplitter.OnMoved(F.SideSplitter);
  AssertEquals(320, F.Settings.SidebarWidth);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertEquals(320, F.SidePanel.Width);
end;

procedure TMainFormTest.SideTabPersists;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.actToggleSidebar.Execute;
  F.ShowSideTab(1);
  AssertTrue('showing a tab shows the sidebar', F.SidePanel.Visible);
  AssertTrue(F.Settings.SidebarVisible);
  AssertTrue(F.actToggleSidebar.Checked);
  AssertEquals(1, F.SideTabs.TabIndex);
  AssertTrue(F.BookmarkList.Visible);
  AssertFalse(F.TocList.Visible);
  AssertFalse(F.SearchList.Visible);
  AssertEquals(1, F.Settings.SidebarTab);
  F.SideTabs.TabIndex := 2;   // what a click on the tab does
  AssertTrue(F.SearchList.Visible);
  AssertFalse(F.BookmarkList.Visible);
  AssertEquals('the search results are not kept (phase-2 M5)', 1, F.Settings.SidebarTab);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertEquals(1, F.SideTabs.TabIndex);
  AssertTrue(F.BookmarkList.Visible);
  AssertFalse(F.TocList.Visible);
  AssertFalse(F.SearchList.Visible);
end;

procedure TMainFormTest.ClickingAChapterGoesThere;
var
  Key: Word;
  R: TRect;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.TocList.ItemIndex := 2;
  Key := VK_DOWN;
  F.TocListKeyDown(F.TocList, Key, []);
  AssertEquals('an arrow only moves the selection', 0, F.View.Position);
  Key := VK_RETURN;
  F.TocListKeyDown(F.TocList, Key, []);
  AssertEquals(F.Session.Toc[2].Position, F.View.Position);
  AssertEquals('the key is taken', 0, Key);
  // a left click: the row under the pointer is the one the press selected
  R := F.TocList.ItemRect(5);
  AssertTrue('row 5 is in view', R.Bottom > R.Top);
  F.TocList.ItemIndex := 5;
  F.TocListMouseUp(F.TocList, mbRight, [], (R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
  AssertEquals('not the right button', F.Session.Toc[2].Position, F.View.Position);
  F.TocListMouseUp(F.TocList, mbLeft, [], (R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
  AssertEquals(F.Session.Toc[5].Position, F.View.Position);
end;

procedure TMainFormTest.ChapterFollowsTheView;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('before the first chapter: the book', 'book', F.StatusLabel.Caption);
  AssertEquals(-1, F.TocList.ItemIndex);
  F.View.GotoPos(F.Session.Toc[3].Position + 10);
  AssertEquals(UTF8Encode(ChapterLine(4)), F.StatusLabel.Caption);
  AssertEquals(3, F.TocList.ItemIndex);
end;

procedure TMainFormTest.TransientStatusReturnsToTheChapter;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse('opening the book says nothing that passes', F.StatusTimer.Enabled);
  F.View.GotoPos(F.Session.Toc[3].Position + 10);
  F.ShowStatus('x');
  AssertEquals('x', F.StatusLabel.Caption);
  AssertTrue(F.StatusTimer.Enabled);
  AssertEquals(5000, F.StatusTimer.Interval);
  F.View.GotoPos(F.Session.Toc[4].Position + 10);
  AssertEquals('a new chapter waits for the message', 'x', F.StatusLabel.Caption);
  AssertEquals('the list follows at once', 4, F.TocList.ItemIndex);
  F.StatusTimer.OnTimer(F.StatusTimer);
  AssertEquals(UTF8Encode(ChapterLine(5)), F.StatusLabel.Caption);
  AssertFalse('one shot', F.StatusTimer.Enabled);
end;

procedure TMainFormTest.BookWithoutChaptersShowsAHint;
var
  Key: Word;
begin
  WriteFile(FDir + 'plain.txt', BookText(300, False));
  AssertTrue(F.OpenBookFile(FDir + 'plain.txt'));
  AssertEquals(1, F.TocList.Count);
  AssertEquals(rsTocEmpty, F.TocList.Items[0]);
  AssertEquals('plain', F.StatusLabel.Caption);
  F.View.GotoPos(5000);
  F.TocList.ItemIndex := 0;
  Key := VK_RETURN;
  F.TocListKeyDown(F.TocList, Key, []);
  AssertEquals('the hint row goes nowhere', 5000, F.View.Position);
end;

procedure TMainFormTest.TruncatedTocSaysSo;
var
  Text: UnicodeString;
  I: Integer;
  Key: Word;
begin
  Text := '';
  for I := 1 to 5001 do
    Text := Text + ChapterLine(I) + #10 + Paragraph + #10;
  WriteFile(FDir + 'long.txt', UTF8Encode(Text));
  AssertTrue(F.OpenBookFile(FDir + 'long.txt'));
  AssertEquals('5000 chapters and a last row', 5001, F.TocList.Count);
  AssertEquals(rsTocTruncated, F.TocList.Items[5000]);
  F.View.GotoPos(F.Session.Toc[10].Position);
  F.TocList.ItemIndex := 5000;
  Key := VK_RETURN;
  F.TocListKeyDown(F.TocList, Key, []);
  AssertEquals('the last row goes nowhere', F.Session.Toc[10].Position, F.View.Position);
end;

procedure TMainFormTest.EncodingChangeRebuildsTheToc;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals(10, F.TocList.Count);
  F.EncGBK.Click;   // the UTF-8 bytes read as GBK: no heading is left
  AssertEquals(1, F.TocList.Count);
  AssertEquals(rsTocEmpty, F.TocList.Items[0]);
  F.EncUTF8.Click;
  AssertEquals(10, F.TocList.Count);
end;

procedure TMainFormTest.ReadingTimeCountsOnlyWhileReading;
var
  T: TDateTime;
begin
  F.AccrueReading(True, Now);
  AssertEquals('no book, nothing to count', '', F.ReadTimeLabel.Caption);
  AssertTrue(F.OpenBookFile(FBook));
  T := Now;
  F.AccrueReading(True, T);
  F.AccrueReading(True, T);
  F.AccrueReading(True, T);
  AssertEquals(3, F.Session.ReadSeconds);
  F.AccrueReading(False, T);
  AssertEquals('another application is active', 3, F.Session.ReadSeconds);
  F.AccrueReading(True, T + 301 / SecsPerDay);
  AssertEquals('nothing read for over five minutes', 3, F.Session.ReadSeconds);
  F.View.NextPage;   // reading again
  F.AccrueReading(True, Now);
  AssertEquals(4, F.Session.ReadSeconds);
  AssertEquals(rsReadLessThanAMinute, F.ReadTimeLabel.Caption);
end;

procedure TMainFormTest.ReadTimeLabelFormats;
begin
  AssertEquals(rsReadLessThanAMinute, ReadTimeText(0));
  AssertEquals(rsReadLessThanAMinute, ReadTimeText(59));
  AssertEquals('已读 1 分钟', ReadTimeText(60));
  AssertEquals('已读 2 分钟', ReadTimeText(125));
  AssertEquals('已读 1 小时 2 分', ReadTimeText(3725));
  AssertEquals('no book, no time', '', F.ReadTimeLabel.Caption);
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals(rsReadLessThanAMinute, F.ReadTimeLabel.Caption);
  F.CloseBook;
  AssertEquals('', F.ReadTimeLabel.Caption);
end;

procedure TMainFormTest.NewerLibraryIsReported;   // library.json has "version": 99
begin
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(rsLibraryNewer, F.NoticeBar.Message);
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('said once', rsLibraryNewer, F.NoticeBar.Message);
end;

procedure TMainFormTest.DamagedLibraryIsReportedAfterASave;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse('nothing to say yet', F.NoticeBar.Visible);
  WriteFile(FDir + 'library.json', '{{{');
  F.View.NextPage;
  F.SaveTimerTimer(F.SaveTimer);
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(rsLibrarySetAside, F.NoticeBar.Message);
  AssertEquals('the status line is left alone', 'book', F.StatusLabel.Caption);
end;

procedure TMainFormTest.SaveFailureIsANotice;
var
  Said: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  // a folder where the save puts its backup: the save cannot finish
  ForceDirectories(FDir + 'library.json.bak');
  WriteFile(FDir + 'library.json.bak' + PathDelim + 'x.txt', 'x');
  F.View.NextPage;
  F.SaveTimerTimer(F.SaveTimer);
  AssertTrue('a notice', F.NoticeBar.Visible);
  Said := F.NoticeBar.Message;
  AssertEquals('why', 1, Pos(Format(rsSaveFailed, ['']), Said));
  F.View.NextPage;
  F.SaveTimerTimer(F.SaveTimer);
  AssertEquals('the same failure is said once', Said, F.NoticeBar.Message);
  F.NoticeBar.Close;
  AssertFalse('closed', F.NoticeBar.Visible);
  DeleteFile(FDir + 'library.json.bak' + PathDelim + 'x.txt');
  RemoveDir(FDir + 'library.json.bak');
end;

procedure TMainFormTest.TwoNoticesAreJoined;   // settings.json and library.json contain '{{{'
begin
  AssertTrue(F.NoticeBar.Visible);
  AssertEquals(rsSettingsReset + ' ' + rsLibraryReset, F.NoticeBar.Message);
end;

procedure TMainFormTest.WritesSidebarSamples;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(F.Session.Toc[3].Position + 10);
  SaveWindowSample(F, 'window-sidebar-light.png');
  F.actToggleMode.Execute;
  SaveWindowSample(F, 'window-sidebar-dark.png');
  F.actToggleMode.Execute;
  F.ShowNotice(rsLibraryNewer);
  SaveWindowSample(F, 'window-notice-light.png');
  AssertTrue(FileExists(LookSampleDir + 'window-notice-light.png'));
end;

{ The first characters of the text at APos, without blanks: how a row starts. }
function ExcerptStart(AForm: TMainForm; APos: Integer): string;
var
  Text: UnicodeString;
begin
  Text := UnicodeStringReplace(AForm.Session.Doc.Excerpt(APos, 30), #$3000, '', [rfReplaceAll]);
  Result := UTF8Encode(Copy(Trim(Text), 1, 4));
end;

procedure TMainFormTest.AddBookmarkListsIt;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('no bookmarks: a hint row', BookmarksEmptyRow, F.BookmarkList.Items[0]);
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  AssertEquals(1, F.BookmarkList.Count);
  AssertEquals('starts with the excerpt', 1, Pos(ExcerptStart(F, 5000), F.BookmarkList.Items[0]));
  AssertTrue('and ends with the place', Pos('%', F.BookmarkList.Items[0]) > 0);
  AssertEquals(0, F.BookmarkList.ItemIndex);
  AssertEquals(rsBookmarkAdded, F.StatusLabel.Caption);
  AssertTrue('the bookmarks tab shows', F.BookmarkList.Visible);
end;

procedure TMainFormTest.AddingTwiceAtTheSamePlaceIsRefused;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  AssertFalse(F.AddBookmarkHere);
  AssertEquals(rsBookmarkExists, F.StatusLabel.Caption);
  AssertEquals(1, F.BookmarkList.Count);
  F.CloseBook;
  AssertFalse('no book, no bookmark', F.AddBookmarkHere);
end;

procedure TMainFormTest.BookmarksSurviveARestart;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertTrue(F.View.HasDoc);
  AssertEquals(1, F.BookmarkList.Count);
  AssertTrue(F.BookmarkList.Items[0] <> BookmarksEmptyRow);
end;

procedure TMainFormTest.ClickingABookmarkGoesThere;
var
  Key: Word;
  R: TRect;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  F.View.GotoStart;
  F.GoToBookmarkAt(0);
  AssertEquals(5000, F.View.Position);
  F.View.GotoStart;
  Key := VK_RETURN;
  F.BookmarkListKeyDown(F.BookmarkList, Key, []);
  AssertEquals(5000, F.View.Position);
  AssertEquals('the key is taken', 0, Key);
  F.View.GotoStart;
  R := F.BookmarkList.ItemRect(0);
  F.BookmarkListMouseUp(F.BookmarkList, mbRight, [], (R.Left + R.Right) div 2,
    (R.Top + R.Bottom) div 2);
  AssertEquals('not the right button', 0, F.View.Position);
  F.BookmarkListMouseUp(F.BookmarkList, mbLeft, [], (R.Left + R.Right) div 2,
    (R.Top + R.Bottom) div 2);
  AssertEquals(5000, F.View.Position);
  F.View.GotoPos(100);
  F.GoToBookmarkAt(7);   // out of range: nothing
  AssertEquals(100, F.View.Position);
  AssertTrue(F.DeleteBookmarkAt(0));
  F.GoToBookmarkAt(0);   // the hint row goes nowhere
  AssertEquals(100, F.View.Position);
end;

procedure TMainFormTest.RightPressSelectsTheRow;
var
  R: TRect;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(1000);  F.AddBookmarkHere;
  F.View.GotoPos(5000);  F.AddBookmarkHere;
  F.BookmarkList.ItemIndex := 0;
  R := F.BookmarkList.ItemRect(1);
  F.BookmarkListMouseDown(F.BookmarkList, mbRight, [ssRight], (R.Left + R.Right) div 2,
    (R.Top + R.Bottom) div 2);
  AssertEquals('the row pointed at', 1, F.BookmarkList.ItemIndex);
  F.MenuBookmarkDelete.Click;
  AssertEquals(1, F.BookmarkList.Count);
  AssertEquals('the other one is left', 1000, F.Session.Bookmarks[0].Position);
  F.BookmarkListMouseDown(F.BookmarkList, mbRight, [ssRight], 5, F.BookmarkList.Height - 3);
  AssertEquals('empty space: nothing selected', -1, F.BookmarkList.ItemIndex);
  F.MenuBookmarkDelete.Click;
  AssertEquals('nothing to act on', 1, F.BookmarkList.Count);
end;

procedure TMainFormTest.RenameShowsTheNewName;
var
  Excerpt: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  Excerpt := ExcerptStart(F, 5000);
  AssertTrue(F.RenameBookmarkAt(0, '雨夜'));
  AssertEquals(1, Pos('雨夜', F.BookmarkList.Items[0]));
  AssertEquals(0, Pos(Excerpt, F.BookmarkList.Items[0]));
  AssertTrue(F.RenameBookmarkAt(0, ''));
  AssertEquals(1, Pos(Excerpt, F.BookmarkList.Items[0]));
  AssertFalse('no such row', F.RenameBookmarkAt(3, 'x'));
end;

procedure TMainFormTest.DeleteRemovesIt;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  AssertTrue(F.AddBookmarkHere);
  AssertTrue(F.DeleteBookmarkAt(0));
  AssertEquals(1, F.BookmarkList.Count);
  AssertEquals(BookmarksEmptyRow, F.BookmarkList.Items[0]);
  AssertFalse('the hint row is no bookmark', F.DeleteBookmarkAt(0));
end;

procedure TMainFormTest.DeleteSelectsTheNeighbour;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(1000);  F.AddBookmarkHere;
  F.View.GotoPos(5000);  F.AddBookmarkHere;
  F.View.GotoPos(9000);  F.AddBookmarkHere;
  AssertTrue(F.DeleteBookmarkAt(1));
  AssertEquals(2, F.BookmarkList.Count);
  AssertEquals('the row now at that index', 1, F.BookmarkList.ItemIndex);
  AssertTrue(F.DeleteBookmarkAt(1));
  AssertEquals('the last one', 0, F.BookmarkList.ItemIndex);
end;

procedure TMainFormTest.BookmarksAreListedInPositionOrder;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(9000);  F.AddBookmarkHere;
  F.View.GotoPos(1000);  F.AddBookmarkHere;
  AssertEquals('the new one is selected where it sorts', 0, F.BookmarkList.ItemIndex);
  F.GoToBookmarkAt(0);
  AssertEquals(1000, F.View.Position);
  F.GoToBookmarkAt(1);
  AssertEquals(9000, F.View.Position);
end;

procedure TMainFormTest.JumpToPercent;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.JumpTo('50%'));
  AssertEquals(Round(0.5 * F.Session.Doc.Length), F.View.Position);
end;

procedure TMainFormTest.JumpToCharacter;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.JumpTo('12345'));
  AssertEquals(12345, F.View.Position);
end;

procedure TMainFormTest.InvalidJumpSaysSo;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(777);
  AssertFalse(F.JumpTo('abc'));
  AssertEquals(rsJumpInvalid, F.StatusLabel.Caption);
  AssertEquals(777, F.View.Position);
end;

procedure TMainFormTest.BookmarkCommandsNeedABook;
begin
  AssertFalse(F.actAddBookmark.Enabled);
  AssertFalse(F.actJump.Enabled);
  AssertEquals('Ctrl+B', ShortCut(VK_B, [ssCtrl]), F.actAddBookmark.ShortCut);
  AssertEquals('Ctrl+G', ShortCut(VK_G, [ssCtrl]), F.actJump.ShortCut);
  AssertTrue('the title bar button', F.BookmarkButton.Action = F.actAddBookmark);
  AssertTrue('the view menu', F.MenuAddBookmark.Action = F.actAddBookmark);
  AssertTrue('the view menu', F.MenuJump.Action = F.actJump);
  AssertFalse(F.JumpTo('50%'));
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.actAddBookmark.Enabled);
  AssertTrue(F.actJump.Enabled);
  F.CloseBook;
  AssertFalse(F.actAddBookmark.Enabled);
  AssertFalse(F.actJump.Enabled);
end;

procedure TMainFormTest.BookmarkSaveFailureIsANotice;
begin
  AssertTrue(F.OpenBookFile(FBook));
  ForceDirectories(FDir + 'library.json.bak');
  WriteFile(FDir + 'library.json.bak' + PathDelim + 'x.txt', 'x');
  F.View.GotoPos(5000);
  AssertTrue('added in memory', F.AddBookmarkHere);
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(1, Pos(Format(rsSaveFailed, ['']), F.NoticeBar.Message));
  AssertEquals('still listed', 1, F.BookmarkList.Count);
  DeleteFile(FDir + 'library.json.bak' + PathDelim + 'x.txt');
  RemoveDir(FDir + 'library.json.bak');
end;

procedure TMainFormTest.BookmarkKeysWork;
var
  Key: Word;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);  F.AddBookmarkHere;
  Key := VK_DELETE;
  F.BookmarkListKeyDown(F.BookmarkList, Key, []);
  AssertEquals(0, Key);
  AssertEquals(BookmarksEmptyRow, F.BookmarkList.Items[0]);
  Key := VK_DELETE;
  F.BookmarkListKeyDown(F.BookmarkList, Key, []);   // the hint row: nothing, no error
  AssertEquals(BookmarksEmptyRow, F.BookmarkList.Items[0]);
end;

procedure TMainFormTest.SidebarListsHavePadding;
begin
  AssertTrue(Pos('padding: 2px 8px', F.TocList.StyleOverride) > 0);
  AssertTrue(Pos('padding: 2px 8px', F.BookmarkList.StyleOverride) > 0);
  AssertTrue(Pos('padding: 2px 8px', F.SearchList.StyleOverride) > 0);
end;

procedure TMainFormTest.DraggedSidebarIsClamped;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.SidePanel.Width := 900;
  F.SideSplitter.OnMoved(F.SideSplitter);
  AssertEquals(F.Scale96ToFont(600), F.SidePanel.Width);
  AssertEquals(600, F.Settings.SidebarWidth);
end;

procedure TMainFormTest.DismissedSaveFailureStaysDismissed;
var
  Said: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  Said := Format(rsSaveFailed, ['disk full']);
  F.ShowNotice(rsLibraryNewer);
  F.NoticeBar.Close;
  F.ShowNotice(Said);
  AssertTrue(F.NoticeBar.Visible);
  F.NoticeBar.Close;   // the last thing dismissed
  AssertFalse(F.NoticeBar.Visible);
  F.ShowNotice(Said);
  AssertFalse('the same text stays hidden', F.NoticeBar.Visible);
  F.ShowNotice(Said);
  AssertFalse('still hidden before a save', F.NoticeBar.Visible);
  F.View.NextPage;
  F.SaveTimerTimer(F.SaveTimer);   // a save that works
  F.ShowNotice(Said);
  AssertTrue('shown again after a good save', F.NoticeBar.Visible);
  AssertEquals(Said, F.NoticeBar.Message);
end;

{ Another copy holds the library's lock: the periodic save is skipped; the third skip in a
  row says so. Once a save writes, a new run of skips says so again. }
procedure TMainFormTest.SkippedSavesShowANotice;
var
  Lock: TFileLock;
  Hold: TFileStream;
  I: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue('the other copy has the lock',
    TFileLock.Acquire(FDir + 'library.json', 100, Lock));
  try
    F.View.NextPage;   // a change for the periodic save
    F.SaveTimerTimer(F.SaveTimer);
    F.SaveTimerTimer(F.SaveTimer);
    AssertFalse('two skipped saves say nothing', F.NoticeBar.Visible);
    F.SaveTimerTimer(F.SaveTimer);
    AssertTrue('the third says so', F.NoticeBar.Visible);
    AssertEquals(rsLibrarySaveSkipped, F.NoticeBar.Message);
  finally
    Lock.Free;
  end;
  F.NoticeBar.Close;
  F.SaveTimerTimer(F.SaveTimer);   // written
  AssertFalse('a save that writes says nothing', F.NoticeBar.Visible);
  // a new run of skips, this time because the file cannot be read: no wait for a lock
  Hold := TFileStream.Create(FDir + 'library.json', fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FDir + 'library.json') then
      Exit;   // nothing more to test where the platform does not enforce the hold
    for I := 1 to 3 do
    begin
      F.View.NextPage;
      F.SaveTimerTimer(F.SaveTimer);
    end;
    AssertTrue('said again', F.NoticeBar.Visible);
    AssertEquals(rsLibrarySaveSkipped, F.NoticeBar.Message);
  finally
    Hold.Free;
  end;
end;

procedure TMainFormTest.WritesBookmarkSample;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(3000);   F.AddBookmarkHere;
  F.View.GotoPos(20000);  F.AddBookmarkHere;
  F.View.GotoPos(5000);   F.AddBookmarkHere;
  F.RenameBookmarkAt(1, '雨夜的开头');
  F.BookmarkList.ItemIndex := 1;
  F.View.GotoPos(5000);
  SaveWindowSample(F, 'window-bookmarks-light.png');
  AssertTrue(FileExists(LookSampleDir + 'window-bookmarks-light.png'));
end;

{ '段' is in every paragraph once: 300 hits. }
procedure TMainFormTest.FindGoesToTheFirstHitAfterThePlace;
var
  Middle, I: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  Middle := F.View.TextLength div 2;
  F.View.GotoPos(Middle);
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(300, Length(F.SearchHits));
  I := F.CurrentHit;
  AssertTrue('a hit is current', I >= 0);
  AssertTrue('not before the place', F.SearchHits[I].Position >= Middle);
  AssertTrue('the first one after it', (I = 0) or (F.SearchHits[I - 1].Position < Middle));
  AssertEquals(F.SearchHits[I].Position, F.View.Position);
  AssertEquals(F.SearchHits[I].Position, F.View.HighlightPos);
  AssertEquals(1, F.View.HighlightLength);
  AssertEquals(Format('%d / %d', [I + 1, 300]), F.FindCountLabel.Caption);
  AssertTrue('the bar shows', F.FindBar.Visible);
  AssertEquals('the search tab', 2, F.SideTabs.TabIndex);
  AssertTrue(F.SearchList.Visible);
  AssertEquals('its row is selected', I, F.SearchList.ItemIndex);
end;

procedure TMainFormTest.FindNextWrapsAround;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(0, F.CurrentHit);
  F.FindPrev;
  AssertEquals('back past the first: the last', 299, F.CurrentHit);
  AssertEquals(rsSearchWrappedToEnd, F.StatusLabel.Caption);
  AssertEquals('300 / 300', F.FindCountLabel.Caption);
  F.StatusTimer.OnTimer(F.StatusTimer);
  F.FindNext;
  AssertEquals('on past the last: the first', 0, F.CurrentHit);
  AssertEquals(rsSearchWrapped, F.StatusLabel.Caption);
  AssertEquals(F.SearchHits[0].Position, F.View.Position);
  F.StatusTimer.OnTimer(F.StatusTimer);
  F.FindNext;
  AssertEquals(1, F.CurrentHit);
  AssertTrue('no wrap, nothing said', F.StatusLabel.Caption <> rsSearchWrapped);
end;

procedure TMainFormTest.FindPrevGoesBack;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.FindNext;
  F.FindNext;
  AssertEquals(2, F.CurrentHit);
  F.FindPrev;
  AssertEquals(1, F.CurrentHit);
  AssertEquals(F.SearchHits[1].Position, F.View.Position);
  AssertEquals(F.SearchHits[1].Position, F.View.HighlightPos);
  AssertEquals('2 / 300', F.FindCountLabel.Caption);
  AssertEquals(1, F.SearchList.ItemIndex);
  AssertTrue(F.StatusLabel.Caption <> rsSearchWrapped);
end;

{ '，' is in every paragraph five times: 1500 hits, more than the list holds. }
procedure TMainFormTest.SearchListsTheHits;
var
  Expected: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(300, F.SearchList.Count);
  Expected := UTF8Encode(#$2026 + F.Session.Doc.Excerpt(Max(0, F.SearchHits[7].Position - 10), 40));
  AssertEquals('an excerpt around the hit', Expected, F.SearchList.Items[7]);
  AssertTrue(F.RunSearch('，', False));
  AssertEquals(1500, Length(F.SearchHits));
  AssertEquals(MaxListedHits + 1, F.SearchList.Count);
  AssertEquals(Format(rsSearchMoreHits, [500]), F.SearchList.Items[MaxListedHits]);
  F.FindPrev;   // the last hit, which is not listed
  AssertEquals(1499, F.CurrentHit);
  AssertEquals('no row for it', -1, F.SearchList.ItemIndex);
  AssertEquals('1500 / 1500', F.FindCountLabel.Caption);
end;

procedure TMainFormTest.ClickingAHitGoesThere;
var
  Key: Word;
  R: TRect;
  Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.SearchList.ItemIndex := 5;
  Key := VK_DOWN;
  F.SearchListKeyDown(F.SearchList, Key, []);
  AssertEquals('an arrow only moves the selection', 0, F.CurrentHit);
  Key := VK_RETURN;
  F.SearchListKeyDown(F.SearchList, Key, []);
  AssertEquals('the key is taken', 0, Key);
  AssertEquals(5, F.CurrentHit);
  AssertEquals(F.SearchHits[5].Position, F.View.Position);
  AssertEquals(F.SearchHits[5].Position, F.View.HighlightPos);
  R := F.SearchList.ItemRect(2);
  AssertTrue('row 2 is in view', R.Bottom > R.Top);
  F.SearchList.ItemIndex := 2;
  F.SearchListMouseUp(F.SearchList, mbRight, [], (R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
  AssertEquals('not the right button', 5, F.CurrentHit);
  F.SearchListMouseUp(F.SearchList, mbLeft, [], (R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
  AssertEquals(2, F.CurrentHit);
  AssertEquals(F.SearchHits[2].Position, F.View.Position);
  AssertTrue(F.RunSearch('，', False));
  Before := F.View.Position;
  F.SearchList.ItemIndex := MaxListedHits;
  Key := VK_RETURN;
  F.SearchListKeyDown(F.SearchList, Key, []);
  AssertEquals('the "more" row goes nowhere', Before, F.View.Position);
end;

procedure TMainFormTest.RegexToggleIsUsed;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('第1[0-9]段', True));
  AssertEquals(10, Length(F.SearchHits));
  AssertTrue(F.RunSearch('第1[0-9]段', False));
  AssertEquals('plain text takes it as it is', 0, Length(F.SearchHits));
  // through the bar: Enter searches with the toggle, and a changed toggle searches again
  F.actFind.Execute;
  F.FindBox.Text := '第1[0-9]段';
  AssertFalse(F.RegexButton.Down);
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(0, Length(F.SearchHits));
  F.RegexButton.Click;
  AssertTrue('the button toggles', F.RegexButton.Down);
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(10, Length(F.SearchHits));
  AssertEquals(0, F.CurrentHit);
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals('nothing changed: the next hit', 1, F.CurrentHit);
  AssertEquals(10, Length(F.SearchHits));
  F.RegexButton.Click;
  AssertFalse('and back up', F.RegexButton.Down);
end;

procedure TMainFormTest.BadRegexSaysSo;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertFalse(F.RunSearch('(', True));
  AssertEquals('why', 1, Pos(Format(rsSearchBadPattern, ['']), F.StatusLabel.Caption));
  AssertTrue('starts with the words', Pos('正则写错了', F.StatusLabel.Caption) = 1);
  AssertEquals('the results are cleared', 0, Length(F.SearchHits));
  AssertEquals(0, F.SearchList.Count);
  AssertEquals(-1, F.CurrentHit);
  AssertEquals(0, F.View.HighlightLength);
  AssertEquals('', F.FindCountLabel.Caption);
  AssertEquals('the wait cursor is gone', Ord(crDefault), Ord(Screen.Cursor));
  AssertFalse('nothing to look for', F.RunSearch('', False));
end;

procedure TMainFormTest.NoHitsSaysSo;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.View.GotoPos(5000);
  AssertTrue(F.RunSearch('没有的词', False));
  AssertEquals(-1, F.CurrentHit);
  AssertEquals(0, Length(F.SearchHits));
  AssertEquals(rsSearchNoHits, F.FindCountLabel.Caption);
  AssertEquals('the view stays', 5000, F.View.Position);
  AssertEquals('the old rows go', 0, F.SearchList.Count);
  AssertEquals('and the old highlight', 0, F.View.HighlightLength);
end;

procedure TMainFormTest.ClosingTheBarClearsTheHighlight;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(1, F.View.HighlightLength);
  F.CloseFindBar;
  AssertFalse(F.FindBar.Visible);
  AssertEquals(0, F.View.HighlightLength);
  AssertEquals('the hits stay', 300, Length(F.SearchHits));
  AssertEquals(300, F.SearchList.Count);
  F.actFindNext.Execute;   // F3 goes on and brings the bar back
  AssertTrue(F.FindBar.Visible);
  AssertEquals(1, F.CurrentHit);
  AssertEquals(F.SearchHits[1].Position, F.View.HighlightPos);
  AssertEquals(1, F.View.HighlightLength);
end;

procedure TMainFormTest.SwitchingBooksClearsTheSearch;

  procedure AssertCleared(const AWhen: string);
  begin
    AssertEquals(AWhen + ': hits', 0, Length(F.SearchHits));
    AssertEquals(AWhen + ': rows', 0, F.SearchList.Count);
    AssertEquals(AWhen + ': highlight', 0, F.View.HighlightLength);
    AssertEquals(AWhen + ': current', -1, F.CurrentHit);
    AssertEquals(AWhen + ': count', '', F.FindCountLabel.Caption);
  end;

begin
  WriteFile(FDir + 'other.txt', BookText(50));
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertTrue(F.OpenBookFile(FDir + 'other.txt'));
  AssertCleared('another book');
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(50, Length(F.SearchHits));
  F.EncGBK.Click;
  AssertCleared('another encoding');
  F.EncUTF8.Click;
  AssertTrue(F.RunSearch('段', False));
  F.CloseBook;
  AssertCleared('closed');
  AssertFalse('no book, no bar', F.FindBar.Visible);
end;

{ A failed open or re-encode leaves the same document on screen: its hits and highlight stay. }
procedure TMainFormTest.FailedOpenKeepsTheSearch;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.FindNext;
  AssertFalse('a folder is no book', F.OpenBookFile(FDir));
  AssertEquals(300, Length(F.SearchHits));
  AssertEquals(1, F.CurrentHit);
  AssertEquals(F.SearchHits[1].Position, F.View.HighlightPos);
  AssertEquals(1, F.View.HighlightLength);
  DeleteFile(FBook);
  F.EncGBK.Click;   // fails: the file is gone
  AssertEquals(300, Length(F.SearchHits));
  AssertEquals(F.SearchHits[1].Position, F.View.HighlightPos);
  AssertEquals(1, F.View.HighlightLength);
end;

procedure TMainFormTest.EscapeInTheBoxClosesTheBar;
var
  Key: Word;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  AssertTrue(F.FindBar.Visible);
  Key := VK_ESCAPE;
  F.FindBox.OnKeyDown(F.FindBox, Key, []);
  AssertEquals('the key is taken', 0, Key);
  AssertFalse(F.FindBar.Visible);
  AssertEquals(0, F.View.HighlightLength);
  // Esc in the view while the bar shows
  F.actFind.Execute;
  AssertTrue(F.FindBar.Visible);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertEquals(0, Key);
  AssertFalse(F.FindBar.Visible);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertEquals('without the bar Esc is left alone', VK_ESCAPE, Key);
end;

procedure TMainFormTest.ShiftEnterInTheBoxGoesBack;
var
  Key: Word;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.actFind.Execute;
  F.FindBox.Text := '段';
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(0, F.CurrentHit);
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(1, F.CurrentHit);
  Key := VK_RETURN;
  F.FindBox.OnKeyDown(F.FindBox, Key, [ssShift]);
  AssertEquals('the key is taken', 0, Key);
  AssertEquals(0, F.CurrentHit);
  Key := VK_RETURN;
  F.FindBox.OnKeyDown(F.FindBox, Key, []);
  AssertEquals('plain Enter is the box''s own', VK_RETURN, Key);
end;

procedure TMainFormTest.FindCommandsOpenTheBar;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse('hidden at first', F.FindBar.Visible);
  F.FindBox.Text := 'abc';
  F.actFind.Execute;
  AssertTrue(F.FindBar.Visible);
  AssertEquals('the text is selected', 3, F.FindBox.SelLength);
  F.CloseFindBar;
  F.actFindNext.Execute;
  AssertTrue('F3 with no search opens the bar', F.FindBar.Visible);
  AssertEquals(-1, F.CurrentHit);
  F.CloseFindBar;
  F.actFindPrev.Execute;
  AssertTrue('Shift+F3 too', F.FindBar.Visible);
  AssertTrue(F.RunSearch('段', False));
  F.FindBox.Text := '段';   // what the box says is what was searched for
  F.actFindNext.Execute;
  AssertEquals(1, F.CurrentHit);
  F.actFindPrev.Execute;
  AssertEquals(0, F.CurrentHit);
  F.FindCloseButton.Click;
  AssertFalse('the close button', F.FindBar.Visible);
end;

procedure TMainFormTest.SearchNeedsABook;
begin
  AssertFalse(F.actFind.Enabled);
  AssertFalse(F.actFindNext.Enabled);
  AssertFalse(F.actFindPrev.Enabled);
  AssertEquals('Ctrl+F', ShortCut(VK_F, [ssCtrl]), F.actFind.ShortCut);
  AssertEquals('F3', ShortCut(VK_F3, []), F.actFindNext.ShortCut);
  AssertEquals('Shift+F3', ShortCut(VK_F3, [ssShift]), F.actFindPrev.ShortCut);
  AssertTrue('the title bar button', F.FindButton.Action = F.actFind);
  AssertTrue('between the sidebar and bookmark buttons',
    (F.SidebarButton.Left < F.FindButton.Left) and (F.FindButton.Left < F.BookmarkButton.Left));
  AssertTrue('the view menu', F.MenuFind.Action = F.actFind);
  AssertFalse(F.RunSearch('x', False));
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.actFind.Enabled);
  AssertTrue(F.actFindNext.Enabled);
  AssertTrue(F.actFindPrev.Enabled);
  F.CloseBook;
  AssertFalse(F.actFind.Enabled);
  AssertFalse(F.actFindNext.Enabled);
  AssertFalse(F.actFindPrev.Enabled);
end;

procedure TMainFormTest.WritesFindSamples;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(F.Session.Toc[2].Position);
  F.actFind.Execute;
  F.FindBox.Text := '青石板';
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(300, Length(F.SearchHits));
  F.FindNext;
  SaveWindowSample(F, 'window-find-light.png');
  F.actToggleMode.Execute;
  F.RegexButton.Down := True;   // the toggle's pressed look
  F.FindBox.Text := '青石.';
  F.FindBox.OnInvokeSearch(F.FindBox);
  AssertEquals(300, Length(F.SearchHits));
  SaveWindowSample(F, 'window-find-dark.png');
  AssertTrue(FileExists(LookSampleDir + 'window-find-dark.png'));
end;

{ A book of "Part N" lines among paragraphs, with no Chinese chapter heading. }
function PartBookText: RawByteString;
var
  I: Integer;
  Text: UnicodeString;
begin
  Text := '';
  for I := 1 to 60 do
  begin
    if I mod 20 = 10 then
      Text := Text + 'Part ' + UnicodeString(IntToStr(I div 20 + 1)) + #10;
    Text := Text + ParagraphHead + UnicodeString(IntToStr(I)) + ParagraphMark + Paragraph + #10;
  end;
  Result := UTF8Encode(Text);
end;

procedure TMainFormTest.ApplyTocPatternRebuildsTheList;
begin
  WriteFile(FDir + 'part.txt', PartBookText);
  AssertTrue(F.OpenBookFile(FDir + 'part.txt'));
  AssertEquals('no chapters yet', rsTocEmpty, F.TocList.Items[0]);
  AssertTrue(F.ApplyTocPattern('^Part \d+'));
  AssertEquals(3, F.TocList.Count);
  AssertEquals('Part 1', F.TocList.Items[0]);
  AssertEquals('Part 3', F.TocList.Items[2]);
  AssertEquals(Format(rsTocUpdated, [3]), F.StatusLabel.Caption);
  AssertEquals('^Part \d+', F.Session.Book.TocPattern);
end;

procedure TMainFormTest.TocPatternSurvivesARestart;
begin
  WriteFile(FDir + 'part.txt', PartBookText);
  AssertTrue(F.OpenBookFile(FDir + 'part.txt'));
  AssertTrue(F.ApplyTocPattern('^Part \d+'));
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertTrue(F.View.HasDoc);
  AssertEquals(3, F.TocList.Count);
  AssertEquals('Part 2', F.TocList.Items[1]);
end;

procedure TMainFormTest.BadTocPatternChangesNothing;
begin
  WriteFile(FDir + 'part.txt', PartBookText);
  AssertTrue(F.OpenBookFile(FDir + 'part.txt'));
  AssertTrue(F.ApplyTocPattern('^Part \d+'));
  AssertFalse(F.ApplyTocPattern('('));
  AssertEquals(3, F.TocList.Count);
  AssertEquals('Part 1', F.TocList.Items[0]);
  AssertEquals('^Part \d+', F.Session.Book.TocPattern);
  AssertTrue('the reason is said', Pos('正则写错了', F.StatusLabel.Caption) = 1);
end;

procedure TMainFormTest.TocRulesNeedABook;
begin
  AssertFalse(F.actTocRules.Enabled);
  AssertFalse(F.ApplyTocPattern('^Part'));
  F.OpenBookFile(FBook);
  AssertTrue(F.actTocRules.Enabled);
  F.CloseBook;
  AssertFalse(F.actTocRules.Enabled);
end;

function Keys(const A: array of Word): TShortcuts;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

procedure TMainFormTest.EveryCommandHasAnAction;
var
  C, D: TCommand;
begin
  for C := Low(TCommand) to High(TCommand) do
  begin
    AssertNotNull(CommandKey(C), F.ActionOf(C));
    AssertTrue(CommandKey(C) + ' is in the action list', F.ActionOf(C).ActionList = F.Actions);
    AssertTrue(CommandKey(C) + ' has a caption', F.ActionOf(C).Caption <> '');
    for D := Low(TCommand) to High(TCommand) do
      if D <> C then
        AssertTrue(CommandKey(C) + ' and ' + CommandKey(D) + ' are two actions',
          F.ActionOf(C) <> F.ActionOf(D));
  end;
  AssertEquals('打开', CommandName(cmOpen));
  AssertEquals('到末尾', CommandName(cmGotoEnd));
  for C := Low(TCommand) to High(TCommand) do
    AssertTrue(CommandKey(C) + ' has a name', CommandName(C) <> '');
end;

procedure TMainFormTest.ReadingKeysWorkOnThePage;

  procedure Check(AKey: Word; AShift: TShiftState; ACommand: TCommand; const AName: string);
  var
    Expected: Integer;
  begin
    Expected := PageAfter(5000, ACommand);
    AssertEquals(AName + ' is taken', 0, PressOnPage(AKey, AShift));
    AssertEquals(AName, Expected, F.View.Position);
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  Check(VK_NEXT, [], cmNextPage, 'PgDn');
  Check(VK_RIGHT, [], cmNextPage, 'Right');
  Check(VK_SPACE, [], cmNextPage, 'Space');
  Check(VK_PRIOR, [], cmPrevPage, 'PgUp');
  Check(VK_LEFT, [], cmPrevPage, 'Left');
  Check(VK_DOWN, [], cmNextLine, 'Down');
  Check(VK_UP, [], cmPrevLine, 'Up');
  Check(VK_DOWN, [ssCtrl], cmNextParagraph, 'Ctrl+Down');
  AssertEquals('Ctrl+End is taken', 0, PressOnPage(VK_END, [ssCtrl]));
  AssertTrue('Ctrl+End goes to the end', F.View.AtEnd);
  AssertEquals('Ctrl+Home is taken', 0, PressOnPage(VK_HOME, [ssCtrl]));
  AssertEquals('Ctrl+Home goes to the start', 0, F.View.Position);
end;

{ Phase-1 #30: the old key table did not look at the modifiers. }
procedure TMainFormTest.ModifiersAreNotIgnored;

  procedure Check(AKey: Word; AShift: TShiftState; const AName: string);
  begin
    F.View.GotoPos(5000);
    AssertEquals(AName + ' is left alone', AKey, PressOnPage(AKey, AShift));
    AssertEquals(AName + ' does not move the page', 5000, F.View.Position);
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  Check(VK_SPACE, [ssShift], 'Shift+Space');
  Check(VK_LEFT, [ssAlt], 'Alt+Left');
  Check(VK_LEFT, [ssCtrl], 'Ctrl+Left');
  Check(VK_NEXT, [ssShift], 'Shift+PgDn');
  Check(VK_DOWN, [ssShift], 'Shift+Down');
  Check(VK_DOWN, [ssCtrl, ssShift], 'Ctrl+Shift+Down');
  Check(VK_END, [], 'End');
end;

procedure TMainFormTest.ReadingKeysDoNotStealTheFindBox;
const
  PageKeys: array[0..6] of Word = (VK_SPACE, VK_NEXT, VK_PRIOR, VK_RIGHT, VK_LEFT, VK_DOWN, VK_UP);
var
  C: TCommand;
  Key: Word;
  Msg: TLMKey;
  I: Integer;
begin
  for C := Low(TCommand) to High(TCommand) do
    if C in ReadingCommands then
    begin
      AssertEquals(CommandKey(C) + ': no shortcut on the action', 0, F.ActionOf(C).ShortCut);
      AssertEquals(CommandKey(C) + ': nor a second one', 0,
        F.ActionOf(C).SecondaryShortCuts.Count);
    end;
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  F.actFind.Execute;
  Key := VK_SPACE;
  F.FindBox.OnKeyDown(F.FindBox, Key, []);
  AssertEquals('the box keeps its space', VK_SPACE, Key);
  AssertEquals('the page stays', 5000, F.View.Position);
  // the form's own dispatch, which comes before any control's: the page keys are no shortcuts
  for I := Low(PageKeys) to High(PageKeys) do
  begin
    Msg := Default(TLMKey);
    Msg.Msg := LM_KEYDOWN;
    Msg.CharCode := PageKeys[I];
    AssertFalse('key ' + IntToStr(PageKeys[I]) + ' is not the form''s', F.IsShortcut(Msg));
  end;
  AssertEquals('the page still stays', 5000, F.View.Position);
  F.CloseFindBar;
  Msg := Default(TLMKey);
  Msg.Msg := LM_KEYDOWN;
  Msg.CharCode := VK_F3;
  AssertTrue('a global command''s key is', F.IsShortcut(Msg));
  AssertTrue('F3 with nothing found opens the bar', F.FindBar.Visible);
end;

procedure TMainFormTest.CustomShortcutIsUsed;
var
  Expected: Integer;
  Msg: TLMKey;
begin
  AssertTrue(F.OpenBookFile(FBook));
  SetShortcuts(cmNextPage, [VK_J]);
  Expected := PageAfter(5000, cmNextPage);
  AssertEquals('J is taken', 0, PressOnPage(VK_J, []));
  AssertEquals('J turns the page', Expected, F.View.Position);
  F.View.GotoPos(5000);
  AssertEquals('PgDn is no longer the next page', VK_NEXT, PressOnPage(VK_NEXT, []));
  AssertEquals(5000, F.View.Position);
  SetShortcuts(cmFind, [ShortCut(VK_K, [ssCtrl])]);
  AssertEquals('Ctrl+K', ShortCut(VK_K, [ssCtrl]), F.actFind.ShortCut);
  AssertEquals('查找 (Ctrl+K)', F.FindButton.Hint);
  AssertEquals('one key, no second', 0, F.actFind.SecondaryShortCuts.Count);
  // a second key for a global command is a secondary shortcut of its action
  SetShortcuts(cmFind, [ShortCut(VK_K, [ssCtrl]), VK_F6]);
  AssertEquals(ShortCut(VK_K, [ssCtrl]), F.actFind.ShortCut);
  AssertEquals(1, F.actFind.SecondaryShortCuts.Count);
  AssertEquals(VK_F6, F.actFind.SecondaryShortCuts.ShortCuts[0]);
  AssertEquals('the hint names the first', '查找 (Ctrl+K)', F.FindButton.Hint);
  Msg := Default(TLMKey);
  Msg.Msg := LM_KEYDOWN;
  Msg.CharCode := VK_F6;
  AssertTrue('the second key works', F.IsShortcut(Msg));
  AssertTrue(F.FindBar.Visible);
  // what the settings file keeps comes back with the next run
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertEquals(ShortCut(VK_K, [ssCtrl]), F.actFind.ShortCut);
  AssertEquals(VK_F6, F.actFind.SecondaryShortCuts.ShortCuts[0]);
  F.View.GotoPos(5000);
  AssertEquals('J again', 0, PressOnPage(VK_J, []));
  AssertTrue(F.View.Position > 5000);
end;

procedure TMainFormTest.HintsFollowShortcuts;
begin
  // the defaults say what the old fixed texts said
  AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
  AssertEquals('打开书籍 (Ctrl+O)', F.OpenButton.Hint);
  AssertEquals('侧栏 (Ctrl+T)', F.SidebarButton.Hint);
  AssertEquals('查找 (Ctrl+F)', F.FindButton.Hint);
  AssertEquals('加书签 (Ctrl+B)', F.BookmarkButton.Hint);
  AssertEquals('上一个 (Shift+F3)', F.FindPrevButton.Hint);
  AssertEquals('下一个 (F3)', F.FindNextButton.Hint);
  AssertEquals('no key: the name alone', rsHintSettings, F.SettingsButton.Hint);
  AssertEquals(rsHintDarkMode, F.ModeButton.Hint);
  SetShortcuts(cmOpen, []);
  AssertEquals('the open hint without its key', rsHintOpen, F.OpenButton.Hint);
  AssertEquals('the empty library''s row', Format(rsRecentEmptyNoKey, [BookFormatsText]),
    F.RecentList.Items[0]);
  AssertEquals(0, Pos('Ctrl+O', F.RecentList.Items[0]));
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals(Format(rsBookmarksEmpty, ['Ctrl+B']), F.BookmarkList.Items[0]);
  SetShortcuts(cmAddBookmark, []);
  AssertEquals('only the name', '加书签', F.BookmarkButton.Hint);
  AssertEquals('the empty bookmark list''s row', rsBookmarksEmptyNoKey, F.BookmarkList.Items[0]);
  AssertEquals(0, Pos('Ctrl+B', F.BookmarkList.Items[0]));
  SetShortcuts(cmAddBookmark, [VK_F2]);
  AssertEquals('加书签 (F2)', F.BookmarkButton.Hint);
  AssertEquals(Format(rsBookmarksEmpty, ['F2']), F.BookmarkList.Items[0]);
  // a command without a default key gets one: its hint says so, whatever the mode
  SetShortcuts(cmToggleMode, [VK_F9]);
  AssertEquals(rsHintDarkMode + ' (F9)', F.ModeButton.Hint);
  F.actToggleMode.Execute;
  AssertEquals(rsHintLightMode + ' (F9)', F.ModeButton.Hint);
end;

{ Phase-3 Task 3 review: a hand-edited settings file can give one key to two commands, or list a
  key twice for one. The first command in TCommand order keeps the key; the others lose it; a key
  listed twice counts once. }
procedure TMainFormTest.DuplicateKeysAreResolved;
var
  S: TReaderSettings;
  CtrlK, CtrlO, CtrlDown: Word;
  C: TCommand;
  All: array of Word;
  I, J: Integer;
  Expected: Integer;

  procedure CheckActions(const AWhen: string);
  begin
    AssertEquals(AWhen + ': find keeps Ctrl+K', CtrlK, F.actFind.ShortCut);
    AssertEquals(AWhen + ': Ctrl+K once, then F3', 1, F.actFind.SecondaryShortCuts.Count);
    AssertEquals(AWhen + ': find keeps F3', VK_F3, F.actFind.SecondaryShortCuts.ShortCuts[0]);
    AssertEquals(AWhen + ': find next loses F3', 0, F.actFindNext.ShortCut);
    AssertEquals(AWhen, 0, F.actFindNext.SecondaryShortCuts.Count);
    AssertEquals(AWhen + ': open keeps Ctrl+O', CtrlO, F.actOpen.ShortCut);
    AssertEquals(AWhen + ': find prev keeps Shift+F3', ShortCut(VK_F3, [ssShift]),
      F.actFindPrev.ShortCut);
    AssertEquals(AWhen + ': and loses Ctrl+O', 0, F.actFindPrev.SecondaryShortCuts.Count);
    AssertEquals(AWhen + ': jump keeps F5', VK_F5, F.actJump.SecondaryShortCuts.ShortCuts[0]);
    AssertEquals(AWhen + ': auto turn loses it', 0, F.actAutoTurn.ShortCut);
    AssertEquals(AWhen + ': save as keeps Ctrl+Down', CtrlDown,
      F.actSaveAs.SecondaryShortCuts.ShortCuts[0]);
    AssertEquals(AWhen + ': next paragraph has no key left', rsCmdNextParagraph,
      F.ShortcutHint(cmNextParagraph));
    AssertEquals(AWhen + ': auto turn''s hint has no key', rsHintAutoTurnStart,
      F.ShortcutHint(cmAutoTurn));
  end;

begin
  CtrlK := ShortCut(VK_K, [ssCtrl]);
  CtrlO := ShortCut(VK_O, [ssCtrl]);
  CtrlDown := ShortCut(VK_DOWN, [ssCtrl]);
  S := F.Settings;
  S.Shortcuts[cmFind] := Keys([CtrlK, CtrlK, VK_F3]);            // F3 is find next's, later
  S.Shortcuts[cmFindPrev] := Keys([ShortCut(VK_F3, [ssShift]), CtrlO]);   // open's, earlier
  S.Shortcuts[cmJump] := Keys([ShortCut(VK_G, [ssCtrl]), VK_F5]);   // auto turn's, later
  // next paragraph's, a page key (Ctrl+C, the copy's, is an editing chord no global command takes)
  S.Shortcuts[cmSaveAs] := Keys([ShortCut(VK_S, [ssCtrl]), CtrlDown]);
  S.Shortcuts[cmPrevPage] := Keys([VK_SPACE, VK_PRIOR, VK_PRIOR]);  // next page's, earlier
  F.ApplySettings(S);
  CheckActions('applied');
  // no key is on two actions
  All := nil;
  for C := Low(TCommand) to High(TCommand) do
  begin
    if F.ActionOf(C).ShortCut <> 0 then
    begin
      SetLength(All, Length(All) + 1);
      All[High(All)] := F.ActionOf(C).ShortCut;
    end;
    for I := 0 to F.ActionOf(C).SecondaryShortCuts.Count - 1 do
    begin
      SetLength(All, Length(All) + 1);
      All[High(All)] := F.ActionOf(C).SecondaryShortCuts.ShortCuts[I];
    end;
  end;
  for I := 0 to High(All) do
    for J := I + 1 to High(All) do
      AssertTrue('key ' + IntToStr(All[I]) + ' is on one action', All[I] <> All[J]);
  // the page keys follow the same rule
  AssertTrue(F.OpenBookFile(FBook));
  Expected := PageAfter(5000, cmNextPage);
  AssertEquals('Space stays the next page''s', 0, PressOnPage(VK_SPACE, []));
  AssertEquals(Expected, F.View.Position);
  Expected := PageAfter(5000, cmPrevPage);
  AssertEquals(0, PressOnPage(VK_PRIOR, []));
  AssertEquals('PgUp, listed twice, is the previous page''s', Expected, F.View.Position);
  F.View.GotoPos(5000);
  AssertEquals('Ctrl+Down is not the page''s any more', VK_DOWN, PressOnPage(VK_DOWN, [ssCtrl]));
  // the same settings, the same keys
  F.ApplyShortcuts;
  CheckActions('again');
end;

procedure TMainFormTest.AutoTurnStartsAndStops;
begin
  AssertEquals('F5', VK_F5, F.actAutoTurn.ShortCut);
  AssertTrue('the title bar button', F.AutoTurnButton.Action = F.actAutoTurn);
  AssertTrue('between the bookmark and mode buttons',
    (F.BookmarkButton.Left < F.AutoTurnButton.Left) and (F.AutoTurnButton.Left < F.ModeButton.Left));
  AssertFalse('no book, no auto turning', F.actAutoTurn.Enabled);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
  AssertEquals('开始自动翻页 (F5)', F.AutoTurnButton.Hint);
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.actAutoTurn.Enabled);
  F.actAutoTurn.Execute;
  AssertTrue('started', F.View.AutoTurning);
  AssertEquals('pause', F.AutoTurnButton.GlyphName);
  AssertEquals('停止自动翻页 (F5)', F.AutoTurnButton.Hint);
  F.actAutoTurn.Execute;
  AssertFalse('stopped', F.View.AutoTurning);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
  AssertEquals('开始自动翻页 (F5)', F.AutoTurnButton.Hint);
end;

procedure TMainFormTest.AutoTurnEndSaysSo;
var
  I: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoEnd;
  F.View.PrevPage;
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  for I := 1 to 100 do
    if F.View.AutoTurning then
      F.View.AutoTurnStep(100000);
  AssertFalse('stopped at the end', F.View.AutoTurning);
  AssertTrue(F.View.AtEnd);
  AssertEquals(rsAutoTurnEnded, F.StatusLabel.Caption);
  AssertTrue('a message that passes', F.StatusTimer.Enabled);
  AssertEquals('the button offers to start again', 'play', F.AutoTurnButton.GlyphName);
end;

procedure TMainFormTest.ClosingTheBookStopsAutoTurn;
begin
  WriteFile(FDir + 'other.txt', BookText(50));
  AssertTrue(F.OpenBookFile(FBook));
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  F.CloseBook;
  AssertFalse('back on the recent page: stopped', F.View.AutoTurning);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
  AssertFalse(F.actAutoTurn.Enabled);
  AssertTrue(F.OpenBookFile(FBook));
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  AssertTrue(F.OpenBookFile(FDir + 'other.txt'));
  AssertFalse('another book: stopped', F.View.AutoTurning);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  F.EncGBK.Click;
  AssertFalse('the book read again in another encoding: stopped', F.View.AutoTurning);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
end;

procedure TMainFormTest.MinimizePausesAutoTurn;
var
  Before: Integer;
begin
  AssertTrue('the form hears its window state change', Assigned(F.OnWindowStateChange));
  AssertTrue(F.OpenBookFile(FBook));
  F.actAutoTurn.Execute;
  F.WindowStateChanged(wsMinimized);
  Before := F.View.Position;
  F.View.AutoTurnStep(100000);
  AssertEquals('waits while minimized', Before, F.View.Position);
  AssertTrue('still on', F.View.AutoTurning);
  F.WindowStateChanged(wsNormal);
  F.View.AutoTurnStep(100000);
  AssertTrue('goes on once restored', F.View.Position > Before);
  F.WindowStateChanged(wsMinimized);
  Before := F.View.Position;
  F.View.AutoTurnStep(100000);
  AssertEquals(Before, F.View.Position);
  F.WindowStateChanged(wsMaximized);
  F.View.AutoTurnStep(100000);
  AssertTrue('restored to maximized goes on too', F.View.Position > Before);
end;

procedure TMainFormTest.AutoTurnCountsAsReading;
var
  T: TDateTime;
  Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  T := Now;
  F.LastActivity := T - 600 / SecsPerDay;   // no key for ten minutes
  Before := F.Session.ReadSeconds;
  F.AccrueReading(True, T);
  AssertEquals('away, and not auto turning', Before, F.Session.ReadSeconds);
  F.actAutoTurn.Execute;
  F.AccrueReading(True, T);
  AssertEquals('auto turning is reading', Before + 1, F.Session.ReadSeconds);
  F.AccrueReading(False, T);
  AssertEquals('but not while another application is active', Before + 1, F.Session.ReadSeconds);
  F.actAutoTurn.Execute;
  AssertFalse(F.View.AutoTurning);
  F.AccrueReading(True, T);
  AssertEquals('stopped, and the last key over 300 s ago', Before + 1, F.Session.ReadSeconds);
end;

procedure TMainFormTest.AutoMovesAreNotUserActivity;
var
  Old: TDateTime;
  Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  Old := Now - 1;
  F.LastActivity := Old;
  F.actAutoTurn.Execute;
  Before := F.View.Position;
  F.View.AutoTurnStep(100000);
  AssertTrue('the page moved', F.View.Position > Before);
  AssertTrue(F.View.LastMoveWasAuto);
  AssertTrue('an auto move is not the user''s', F.LastActivity = Old);
  F.View.NextPage;
  AssertTrue('the user''s move is', F.LastActivity > Old);
end;

{ Phase-2 T7. }
procedure TMainFormTest.KeyAndWheelCountAsActivity;
var
  Key: Word;
  Handled: Boolean;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.LastActivity := 0;
  Key := VK_A;   // not even a command
  F.View.OnKeyDown(F.View, Key, []);
  AssertTrue('a key on the page', F.LastActivity > 0);
  F.LastActivity := 0;
  Handled := False;
  F.View.OnMouseWheel(F.View, [], -120, Point(10, 10), Handled);
  AssertTrue('the wheel on the page', F.LastActivity > 0);
  AssertFalse('the view scrolls itself', Handled);
end;

{ --- Phase-3 Task 7: full screen with bars over the page, the pointer, window placement, the
  reading column's minimum width. A form that is never shown has no window state to switch and
  is never laid out: the tests read IsFullScreen and the bars, call EdgeTick with the pointer and
  the time, and lay the form out themselves (LayOut) where the page's size is asserted. --- }

{ ASeconds after AT. }
function After(AT: TDateTime; ASeconds: Double): TDateTime;
begin
  Result := AT + ASeconds / SecsPerDay;
end;

procedure TMainFormTest.FullScreenHidesTheBars;
var
  Before: TRect;
begin
  AssertEquals('F11', VK_F11, F.actFullScreen.ShortCut);
  AssertEquals('and Alt+Enter', ShortCut(VK_RETURN, [ssAlt]),
    F.actFullScreen.SecondaryShortCuts.ShortCuts[0]);
  AssertTrue('the title bar button', F.FullScreenButton.Action = F.actFullScreen);
  AssertTrue('right of the settings button', F.SettingsButton.Left < F.FullScreenButton.Left);
  AssertEquals('maximize', F.FullScreenButton.GlyphName);
  AssertEquals('全屏 (F11)', F.FullScreenButton.Hint);
  AssertTrue(F.OpenBookFile(FBook));
  LayOut(F);
  Before := F.ReadColumn.BoundsRect;
  F.actFullScreen.Execute;
  AssertTrue(F.IsFullScreen);
  AssertTrue('the window covers its monitor', F.WindowState = wsFullScreen);
  AssertFalse('no title bar', F.WindowBar.Visible);
  AssertFalse('no status bar', F.BottomBar.Visible);
  AssertFalse('no sidebar', F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertTrue('the setting stays', F.Settings.SidebarVisible);
  AssertTrue(F.actToggleSidebar.Checked);
  AssertTrue('the edges are watched', F.EdgeTimer.Enabled);
  AssertEquals('minimize', F.FullScreenButton.GlyphName);
  AssertEquals('退出全屏 (F11)', F.FullScreenButton.Hint);
  LayOut(F);
  AssertEquals('the page has the whole width', F.ClientWidth - F.ReadScroll.Width,
    F.ReadColumn.Width);
  AssertEquals('and the whole height', F.ClientHeight, F.ReadColumn.Height);
  F.EdgeTick(Point(500, 2), Now);   // a bar over the page when full screen ends
  AssertTrue(F.WindowBar.Visible);
  F.actFullScreen.Execute;
  AssertFalse(F.IsFullScreen);
  AssertTrue('the window as it was', F.WindowState = wsNormal);
  AssertFalse('the edges are not watched', F.EdgeTimer.Enabled);
  AssertTrue(F.WindowBar.Visible);
  AssertTrue('the title bar is laid out again', F.WindowBar.Align = alTop);
  AssertTrue(F.BottomBar.Visible);
  AssertTrue(F.BottomBar.Align = alBottom);
  AssertTrue(F.SidePanel.Visible);
  AssertTrue(F.SidePanel.Align = alLeft);
  AssertTrue(F.SideSplitter.Visible);
  AssertEquals('maximize', F.FullScreenButton.GlyphName);
  AssertEquals('全屏 (F11)', F.FullScreenButton.Hint);
  LayOut(F);
  AssertEquals('the page where it was: left', Before.Left, F.ReadColumn.Left);
  AssertEquals('top', Before.Top, F.ReadColumn.Top);
  AssertEquals('width', Before.Right - Before.Left, F.ReadColumn.Width);
  AssertEquals('height', Before.Bottom - Before.Top, F.ReadColumn.Height);
  AssertEquals('the title bar on top', 0, F.WindowBar.Top);
  // the sidebar comes back as its setting says
  F.actToggleSidebar.Execute;
  F.SetFullScreen(True);
  F.SetFullScreen(False);
  AssertFalse('hidden as set', F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertTrue(F.WindowBar.Visible);
  F.actToggleSidebar.Execute;
  // maximized before, maximized after
  F.WindowState := wsMaximized;
  F.SetFullScreen(True);
  AssertTrue(F.WindowState = wsFullScreen);
  F.SetFullScreen(False);
  AssertTrue('maximized again', F.WindowState = wsMaximized);
  F.WindowState := wsNormal;
  // the window leaves full screen by itself (the title bar's restore button, a double-click on
  // it): the bars follow; minimized and shown again it stays
  F.SetFullScreen(True);
  F.WindowStateChanged(wsMinimized);
  F.WindowStateChanged(wsFullScreen);
  AssertTrue('minimized and back: still full screen', F.IsFullScreen);
  AssertFalse(F.WindowBar.Visible);
  F.WindowStateChanged(wsNormal);
  AssertFalse('restored by the window', F.IsFullScreen);
  AssertTrue(F.WindowBar.Visible);
  AssertTrue(F.WindowBar.Align = alTop);
  AssertTrue(F.SidePanel.Visible);
  AssertFalse(F.EdgeTimer.Enabled);
  // with the notice strip showing, the title bar comes back above it, the sidebar before its
  // splitter, though both bars were brought over the page
  F.ShowNotice(rsLibraryNewer);
  F.SetFullScreen(True);
  LayOut(F);
  AssertEquals('the strip at the top of the screen', 0, F.NoticeBar.Top);
  F.EdgeTick(Point(500, 2), Now);
  F.EdgeTick(Point(2, 300), Now);
  F.SetFullScreen(False);
  LayOut(F);
  AssertEquals('the title bar first', 0, F.WindowBar.Top);
  AssertEquals('the strip below it', F.WindowBar.Height, F.NoticeBar.Top);
  AssertEquals('the sidebar at the left', 0, F.SidePanel.Left);
  AssertEquals('its splitter after it', F.SidePanel.Width, F.SideSplitter.Left);
  AssertEquals('the page after them', F.SideSplitter.Left + F.SideSplitter.Width,
    F.ReadColumn.Left);
  AssertEquals('and below them', F.NoticeBar.Top + F.NoticeBar.Height, F.ReadColumn.Top);
end;

procedure TMainFormTest.TopEdgeShowsTheTitleBarAsAnOverlay;
var
  W, H: Integer;
  Column: TRect;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.EdgeTick(Point(500, 2), Now);
  AssertTrue('not in full screen the edges do nothing', F.WindowBar.Align = alTop);
  F.SetFullScreen(True);
  LayOut(F);
  W := F.View.Width;
  H := F.View.Height;
  Column := F.ReadColumn.BoundsRect;
  F.EdgeTick(Point(500, 300), Now);
  AssertFalse('the middle of the page brings nothing', F.WindowBar.Visible);
  F.EdgeTick(Point(500, 2), Now);
  AssertTrue('the top edge brings the title bar', F.WindowBar.Visible);
  AssertTrue('over the page, not in the layout', F.WindowBar.Align = alNone);
  AssertEquals('at the top', 0, F.WindowBar.Top);
  AssertEquals(0, F.WindowBar.Left);
  AssertEquals('the whole width', F.ClientWidth, F.WindowBar.Width);
  AssertEquals('above everything', F.ControlCount - 1, F.GetControlIndex(F.WindowBar));
  LayOut(F);
  AssertEquals('the page keeps its width', W, F.View.Width);
  AssertEquals('and its height', H, F.View.Height);
  AssertTrue('the column stays where it was', EqualRect(Column, F.ReadColumn.BoundsRect));
  AssertFalse('the status bar stays away', F.BottomBar.Visible);
  AssertFalse('the sidebar too', F.SidePanel.Visible);
end;

procedure TMainFormTest.OverlayHidesAfterTheMouseLeaves;
var
  T: TDateTime;
  W, H, Near, Away: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.SetFullScreen(True);
  LayOut(F);
  W := F.View.Width;
  H := F.View.Height;
  T := Now;
  F.EdgeTick(Point(500, 2), T);
  AssertTrue(F.WindowBar.Visible);
  F.EdgeTick(Point(500, 300), After(T, 0.3));
  AssertTrue('0.3 s after the pointer left: still there', F.WindowBar.Visible);
  F.EdgeTick(Point(500, 300), After(T, 0.6));
  AssertFalse('0.6 s: gone', F.WindowBar.Visible);
  LayOut(F);
  AssertEquals('hiding it does not move the page', W, F.View.Width);
  AssertEquals(H, F.View.Height);
  // 8 px round the bar still count as on it
  Near := F.WindowBar.Height + 7;
  Away := F.WindowBar.Height + 8;
  F.EdgeTick(Point(500, 2), After(T, 1));
  F.EdgeTick(Point(500, Near), After(T, 1.4));
  F.EdgeTick(Point(500, Near), After(T, 2.0));
  AssertTrue('just below the bar it stays', F.WindowBar.Visible);
  F.EdgeTick(Point(500, Away), After(T, 2.3));
  AssertTrue('0.3 s off it', F.WindowBar.Visible);
  F.EdgeTick(Point(500, Away), After(T, 2.6));
  AssertFalse('0.6 s off it', F.WindowBar.Visible);
end;

procedure TMainFormTest.BottomAndLeftEdges;
var
  T: TDateTime;
  W, H, Bottom: Integer;
begin
  T := Now;
  Bottom := F.ClientHeight - 2;
  F.SetFullScreen(True);   // on the recent page
  F.EdgeTick(Point(2, 300), T);
  AssertFalse('no book, no sidebar', F.SidePanel.Visible);
  F.EdgeTick(Point(500, Bottom), T);
  AssertTrue('the status bar comes all the same', F.BottomBar.Visible);
  F.SetFullScreen(False);
  AssertTrue(F.OpenBookFile(FBook));
  F.SetFullScreen(True);
  LayOut(F);
  W := F.View.Width;
  H := F.View.Height;
  F.EdgeTick(Point(500, Bottom), T);
  AssertTrue('the bottom edge brings the status bar', F.BottomBar.Visible);
  AssertTrue(F.BottomBar.Align = alNone);
  AssertEquals('at the bottom', F.ClientHeight, F.BottomBar.Top + F.BottomBar.Height);
  AssertEquals(0, F.BottomBar.Left);
  AssertEquals('the whole width', F.ClientWidth, F.BottomBar.Width);
  F.EdgeTick(Point(2, 300), T);
  AssertTrue('the left edge brings the sidebar', F.SidePanel.Visible);
  AssertTrue(F.SidePanel.Align = alNone);
  AssertEquals(0, F.SidePanel.Left);
  AssertEquals('the whole height', F.ClientHeight, F.SidePanel.Height);
  AssertEquals('its width', F.Scale96ToFont(F.Settings.SidebarWidth), F.SidePanel.Width);
  AssertEquals('above everything', F.ControlCount - 1, F.GetControlIndex(F.SidePanel));
  AssertFalse('no splitter over the page', F.SideSplitter.Visible);
  AssertFalse('the title bar stays away', F.WindowBar.Visible);
  LayOut(F);
  AssertEquals('the page keeps its width', W, F.View.Width);
  AssertEquals('and its height', H, F.View.Height);
  F.EdgeTick(Point(500, 300), After(T, 0.6));
  AssertFalse('both go once the pointer is away', F.BottomBar.Visible);
  AssertFalse(F.SidePanel.Visible);
  // a bar that goes with the keys on it gives them to the page
  F.EdgeTick(Point(2, 300), After(T, 1));
  F.ActiveControl := F.TocList;
  F.EdgeTick(Point(500, 300), After(T, 1.6));
  AssertFalse(F.SidePanel.Visible);
  AssertTrue('the keys go to the page', F.ActiveControl = F.View);
  // full screen ends with the keys on the sidebar: they stay when it shows...
  F.EdgeTick(Point(2, 300), After(T, 2));
  F.ActiveControl := F.TocList;
  F.SetFullScreen(False);
  AssertTrue(F.SidePanel.Visible);
  AssertTrue('the keys stay on the list', F.ActiveControl = F.TocList);
  // ...and go to the page when its setting hides it
  F.actToggleSidebar.Execute;
  F.SetFullScreen(True);
  F.EdgeTick(Point(2, 300), After(T, 3));
  AssertTrue('the left edge brings it all the same', F.SidePanel.Visible);
  F.ActiveControl := F.TocList;
  F.SetFullScreen(False);
  AssertFalse(F.SidePanel.Visible);
  AssertTrue('the keys go to the page', F.ActiveControl = F.View);
  F.actToggleSidebar.Execute;
  // the sidebar over the page goes with the book
  F.SetFullScreen(True);
  F.EdgeTick(Point(2, 300), After(T, 4));
  AssertTrue(F.SidePanel.Visible);
  F.CloseBook;
  AssertFalse('the book closed: the sidebar goes', F.SidePanel.Visible);
  F.EdgeTick(Point(2, 300), After(T, 4.1));
  AssertFalse('and does not come back', F.SidePanel.Visible);
end;

procedure TMainFormTest.PointerHidesAfterThreeSeconds;
var
  T: TDateTime;
  P: TPoint;
begin
  AssertTrue(F.OpenBookFile(FBook));
  P := Point(500, 300);
  T := Now;
  F.EdgeTick(P, T);
  F.EdgeTick(P, After(T, 10));
  AssertTrue('not in full screen it never hides', F.View.Cursor = crIBeam);
  F.SetFullScreen(True);
  LayOut(F);
  F.EdgeTick(P, T);
  F.EdgeTick(P, After(T, 2.9));
  AssertTrue('2.9 s at rest: still there', F.View.Cursor = crIBeam);
  F.EdgeTick(P, After(T, 3.1));
  AssertTrue('3.1 s at rest: hidden', F.View.Cursor = crNone);
  F.EdgeTick(Point(501, 300), After(T, 3.2));
  AssertTrue('a move brings it back', F.View.Cursor = crIBeam);
  F.EdgeTick(Point(501, 300), After(T, 6.0));
  F.EdgeTick(Point(501, 300), After(T, 6.3));
  AssertTrue('hidden again', F.View.Cursor = crNone);
  F.View.OnMouseMove(F.View, [], 40, 40);
  AssertTrue('a move on the page brings it back at once', F.View.Cursor = crIBeam);
  // not over the page: on a bar over it
  F.EdgeTick(Point(500, 2), After(T, 10));
  F.EdgeTick(Point(500, 2), After(T, 14));
  AssertTrue(F.WindowBar.Visible);
  AssertTrue('on the title bar it stays', F.View.Cursor = crIBeam);
  // leaving full screen with it hidden brings it back
  F.EdgeTick(P, After(T, 20));
  F.EdgeTick(P, After(T, 24));
  AssertTrue(F.View.Cursor = crNone);
  F.SetFullScreen(False);
  AssertTrue('full screen ends: back', F.View.Cursor = crIBeam);
  F.EdgeTick(P, After(T, 30));
  F.EdgeTick(P, After(T, 40));
  AssertTrue('and it no longer hides', F.View.Cursor = crIBeam);
end;

procedure TMainFormTest.EscClosesFindBarFirst;
var
  Key: Word;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.SetFullScreen(True);
  AssertTrue(F.FindBar.Visible);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertEquals('taken', 0, Key);
  AssertFalse('the find bar closes first', F.FindBar.Visible);
  AssertTrue('still full screen', F.IsFullScreen);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertEquals(0, Key);
  AssertFalse('then full screen ends', F.IsFullScreen);
  AssertTrue(F.WindowBar.Visible);
  // on the sidebar over the page: the same
  F.SetFullScreen(True);
  F.EdgeTick(Point(2, 300), Now);
  AssertTrue(F.SidePanel.Visible);
  F.actFind.Execute;
  Key := VK_ESCAPE;
  F.SearchList.OnKeyDown(F.SearchList, Key, []);
  AssertEquals(0, Key);
  AssertFalse('the find bar first', F.FindBar.Visible);
  AssertTrue(F.IsFullScreen);
  Key := VK_ESCAPE;
  F.TocList.OnKeyDown(F.TocList, Key, []);
  AssertEquals(0, Key);
  AssertFalse('then full screen', F.IsFullScreen);
  F.SetFullScreen(True);
  F.EdgeTick(Point(2, 300), Now);
  Key := VK_ESCAPE;
  F.BookmarkList.OnKeyDown(F.BookmarkList, Key, []);
  AssertEquals(0, Key);
  AssertFalse('from the bookmarks too', F.IsFullScreen);
  // the find box closes its bar, nothing more
  F.SetFullScreen(True);
  F.actFind.Execute;
  Key := VK_ESCAPE;
  F.FindBox.OnKeyDown(F.FindBox, Key, []);
  AssertFalse(F.FindBar.Visible);
  AssertTrue('the box only closes its bar', F.IsFullScreen);
  F.SetFullScreen(False);
  Key := VK_ESCAPE;
  F.TocList.OnKeyDown(F.TocList, Key, []);
  AssertEquals('not in full screen the lists leave Esc alone', VK_ESCAPE, Key);
  // on the recent page the list is the page
  F.CloseBook;
  F.SetFullScreen(True);
  Key := VK_ESCAPE;
  F.RecentList.OnKeyDown(F.RecentList, Key, []);
  AssertEquals(0, Key);
  AssertFalse(F.IsFullScreen);
end;

procedure TMainFormTest.FullScreenIsNotRestored;
var
  Act: TCloseAction;
begin
  // what LCL keeps of a shown window in the normal state (its restored bounds), which a window
  // that is never shown does not get by itself
  F.SetRestoredBounds(120, 90, 820, 560);
  F.SetFullScreen(True);
  F.SetBounds(0, 0, 1920, 1080);   // TTyForm covers the monitor
  Act := caFree;
  F.OnClose(F, Act);
  AssertEquals('the normal bounds: left', 120, F.Settings.WindowLeft);
  AssertEquals('top', 90, F.Settings.WindowTop);
  AssertEquals('width', 820, F.Settings.WindowWidth);
  AssertEquals('height', 560, F.Settings.WindowHeight);
  AssertFalse('not maximized before full screen', F.Settings.WindowMaximized);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertFalse('the next run is not full screen', F.IsFullScreen);
  AssertTrue(F.WindowState = wsNormal);
  AssertTrue(F.WindowBar.Visible);
  AssertEquals('where it was before full screen', 120, F.Left);
  AssertEquals(90, F.Top);
  AssertEquals(820, F.Width);
  AssertEquals(560, F.Height);
  // maximized before full screen: maximized next time
  F.WindowState := wsMaximized;
  F.SetFullScreen(True);
  F.SetBounds(0, 0, 1920, 1080);
  F.OnClose(F, Act);
  AssertTrue('maximized before full screen', F.Settings.WindowMaximized);
  AssertEquals('the normal width still', 820, F.Settings.WindowWidth);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertFalse(F.IsFullScreen);
  AssertTrue('maximized', F.WindowState = wsMaximized);
end;

procedure TMainFormTest.RestoredBoundsAreStored;
var
  Act: TCloseAction;
begin
  // normal: the bounds it has
  F.SetBounds(100, 70, 800, 600);
  Act := caFree;
  F.OnClose(F, Act);
  AssertEquals(100, F.Settings.WindowLeft);
  AssertEquals(70, F.Settings.WindowTop);
  AssertEquals(800, F.Settings.WindowWidth);
  AssertEquals(600, F.Settings.WindowHeight);
  AssertFalse(F.Settings.WindowMaximized);
  // resized in the normal state (LCL keeps that as the restored bounds), then maximized
  F.SetRestoredBounds(130, 95, 840, 580);
  F.WindowState := wsMaximized;
  F.SetBounds(0, 0, 1920, 1040);
  F.OnClose(F, Act);
  AssertEquals('the resized normal bounds, not the maximized ones: left', 130,
    F.Settings.WindowLeft);
  AssertEquals('top', 95, F.Settings.WindowTop);
  AssertEquals('width', 840, F.Settings.WindowWidth);
  AssertEquals('height', 580, F.Settings.WindowHeight);
  AssertTrue(F.Settings.WindowMaximized);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertTrue('maximized again', F.WindowState = wsMaximized);
  AssertEquals('over the normal bounds', 840, F.RestoredWidth);
  AssertEquals(580, F.RestoredHeight);
  AssertEquals(130, F.RestoredLeft);
  AssertEquals(95, F.RestoredTop);
end;

{ Phase-2 M9. Controller's ruling R3: the column keeps at least 320 logical px and the sidebar
  at least 180; the exact width the sidebar gets is not pinned. }
procedure TMainFormTest.ReadingColumnKeepsAMinimumWidth;
var
  Kept: Integer;

  function Logical(APx: Integer): Integer;
  begin
    Result := F.ScaleFontTo96(APx);
  end;

  procedure Resize(ALogicalWidth: Integer);
  begin
    F.Width := F.Scale96ToFont(ALogicalWidth);
    F.FormResize(F);   // what the window's OnResize runs
    LayOut(F);
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  Resize(700);
  F.SidePanel.Width := F.Scale96ToFont(600);
  F.SideSplitter.OnMoved(F.SideSplitter);
  LayOut(F);
  AssertTrue('the sidebar gives way: ' + IntToStr(Logical(F.SidePanel.Width)),
    Logical(F.SidePanel.Width) < 600);
  AssertTrue('down to its minimum at most', Logical(F.SidePanel.Width) >= SidebarMinWidth);
  AssertTrue('the reading column keeps 320 px: ' + IntToStr(Logical(F.ReadColumn.Width)),
    Logical(F.ReadColumn.Width) >= 320);
  AssertEquals('the width kept is the one shown', Logical(F.SidePanel.Width),
    F.Settings.SidebarWidth);
  Kept := F.Settings.SidebarWidth;
  // a narrower window narrows the sidebar
  Resize(560);
  AssertTrue(F.SidePanel.Visible);
  AssertTrue('narrower: ' + IntToStr(Logical(F.SidePanel.Width)),
    Logical(F.SidePanel.Width) < Kept);
  AssertTrue(Logical(F.SidePanel.Width) >= SidebarMinWidth);
  AssertTrue('the column keeps 320 px: ' + IntToStr(Logical(F.ReadColumn.Width)),
    Logical(F.ReadColumn.Width) >= 320);
  AssertEquals('the window does not change the setting', Kept, F.Settings.SidebarWidth);
  // narrower still: the sidebar makes way, its setting stays
  Resize(480);
  AssertFalse('no room for the sidebar', F.SidePanel.Visible);
  AssertFalse(F.SideSplitter.Visible);
  AssertTrue('the setting stays on', F.Settings.SidebarVisible);
  AssertTrue(F.actToggleSidebar.Checked);
  AssertTrue(Logical(F.ReadColumn.Width) >= 320);
  // wide again: the sidebar is back at its width
  Resize(960);
  AssertTrue(F.SidePanel.Visible);
  AssertTrue(F.SideSplitter.Visible);
  AssertEquals(F.Scale96ToFont(Kept), F.SidePanel.Width);
end;

procedure TMainFormTest.WritesFullScreenSample;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoProgress(0.234);
  F.SetFullScreen(True);
  F.SetBounds(0, 0, 1280, 800);   // the monitor TTyForm covers
  F.FormResize(F);
  F.EdgeTick(Point(600, 2), Now);
  AssertTrue(F.IsFullScreen);
  AssertTrue('the title bar over the page', F.WindowBar.Visible and (F.WindowBar.Align = alNone));
  AssertFalse(F.BottomBar.Visible);
  SaveWindowSample(F, 'window-fullscreen-light.png');
  AssertTrue(FileExists(LookSampleDir + 'window-fullscreen-light.png'));
end;

{ --- Phase-3 Task 8: click to turn pages. The clicks go through the view's own mouse handling
  (its MouseDown, MouseMove and MouseUp, which run its OnMouse* events), at the time now; the
  hold is timed through PagePress / PageRelease. OnInFront stands for the window having been
  in front before the click. --- }

type
  TViewAccess = class(TTyReaderView);

{ A left click on the page, APercent of its width from the left, halfway down; released AOffset
  px to the right of the press. }
procedure TMainFormTest.ClickPage(APercent: Integer; AOffset: Integer);
var
  X, Y: Integer;
begin
  X := F.View.Width * APercent div 100;
  Y := F.View.Height div 2;
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], X, Y);
  TViewAccess(F.View).MouseUp(mbLeft, [], X + AOffset, Y);
end;

procedure TMainFormTest.TurnByClicks;
var
  S: TReaderSettings;
begin
  S := F.Settings;
  AssertFalse('off by default: a click is for marking text', S.ClickToTurn);
  S.ClickToTurn := True;
  F.ApplySettings(S);
end;

procedure TMainFormTest.ClickRightTwoThirdsTurnsForward;
var
  Expected, X, Y: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  Expected := PageAfter(5000, cmNextPage);
  ClickPage(50);
  AssertEquals('the middle turns forward', Expected, F.View.Position);
  Expected := PageAfter(5000, cmNextPage);
  ClickPage(34);
  AssertEquals('just past the left third', Expected, F.View.Position);
  Expected := PageAfter(5000, cmNextPage);
  ClickPage(99);
  AssertEquals('the right edge', Expected, F.View.Position);
  // the right button is the menu's
  F.View.GotoPos(Expected);
  X := F.View.Width div 2;
  Y := F.View.Height div 2;
  TViewAccess(F.View).MouseDown(mbRight, [ssRight], X, Y);
  TViewAccess(F.View).MouseUp(mbRight, [], X, Y);
  AssertEquals('a right click turns nothing', Expected, F.View.Position);
end;

procedure TMainFormTest.ClickLeftThirdTurnsBack;
var
  Expected: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  Expected := PageAfter(5000, cmPrevPage);
  ClickPage(20);
  AssertEquals('the left third turns back', Expected, F.View.Position);
  Expected := PageAfter(5000, cmPrevPage);
  ClickPage(1);
  AssertEquals('the left edge', Expected, F.View.Position);
  Expected := PageAfter(5000, cmPrevPage);
  ClickPage(32);
  AssertEquals('just inside the left third', Expected, F.View.Position);
end;

procedure TMainFormTest.ClickToTurnCanBeOff;
var
  S: TReaderSettings;
  Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  S := F.Settings;
  S.ClickToTurn := False;
  F.ApplySettings(S);
  F.View.GotoPos(5000);
  Before := F.View.Position;
  ClickPage(50);
  AssertEquals('off: the middle turns nothing', Before, F.View.Position);
  ClickPage(20);
  AssertEquals('off: nor the left third', Before, F.View.Position);
  S.ClickToTurn := True;
  F.ApplySettings(S);
  ClickPage(50);
  AssertTrue('on again', F.View.Position > Before);
end;

procedure TMainFormTest.DragDoesNotTurn;
var
  Before, Expected, X, Y, Slop: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  F.View.GotoPos(5000);
  Before := F.View.Position;
  ClickPage(50, 20);
  AssertEquals('released 20 px from the press', Before, F.View.Position);
  ClickPage(20, 20);
  AssertEquals('on the left third too', Before, F.View.Position);
  // dragged away and brought back to where it was pressed
  X := F.View.Width div 2;
  Y := F.View.Height div 2;
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], X, Y);
  TViewAccess(F.View).MouseMove([ssLeft], X, Y + 20);
  TViewAccess(F.View).MouseMove([ssLeft], X, Y);
  TViewAccess(F.View).MouseUp(mbLeft, [], X, Y);
  AssertEquals('dragged between', Before, F.View.Position);
  // a hand that shakes a little still clicks
  Slop := F.Scale96ToFont(4);
  Expected := PageAfter(Before, cmNextPage);
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], X, Y);
  TViewAccess(F.View).MouseMove([ssLeft], X - Slop, Y + Slop);
  TViewAccess(F.View).MouseUp(mbLeft, [], X + Slop, Y - Slop);
  AssertEquals('4 px is still a click', Expected, F.View.Position);
end;

procedure TMainFormTest.LongHoldDoesNotTurn;
var
  Before, Expected: Integer;
  P: TPoint;
  T: TDateTime;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  F.View.GotoPos(5000);
  Before := F.View.Position;
  P := Point(F.View.Width div 2, F.View.Height div 2);
  T := Now;
  F.PagePress(mbLeft, P, T);
  F.PageRelease(mbLeft, P, After(T, 0.6));
  AssertEquals('held 600 ms: a hold, not a click', Before, F.View.Position);
  F.PagePress(mbLeft, Point(10, P.Y), T);
  F.PageRelease(mbLeft, Point(10, P.Y), After(T, 0.6));
  AssertEquals('on the left third too', Before, F.View.Position);
  Expected := PageAfter(Before, cmNextPage);
  F.PagePress(mbLeft, P, T);
  F.PageRelease(mbLeft, P, After(T, 0.39));
  AssertEquals('390 ms is a click', Expected, F.View.Position);
end;

procedure TMainFormTest.ActivatingClickDoesNotTurn;
var
  Before, Expected, X, Y: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := False;
  F.View.GotoPos(5000);
  Before := F.View.Position;
  ClickPage(50);
  AssertEquals('the click only brought the window to the front', Before, F.View.Position);
  // asked at the press: in front by the release, as the activation leaves it, turns nothing
  X := F.View.Width div 2;
  Y := F.View.Height div 2;
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], X, Y);
  FInFront := True;
  TViewAccess(F.View).MouseUp(mbLeft, [], X, Y);
  AssertEquals('in front only by the release', Before, F.View.Position);
  Expected := PageAfter(Before, cmNextPage);
  ClickPage(50);
  AssertEquals('the next click turns', Expected, F.View.Position);
end;

{ --- copying the text marked; save the book as UTF-8. The clipboard is a stub. --- }

{ The text of a file, as UTF-8. }
function Utf8FileText(const AFileName: string): RawByteString;
begin
  Result := ReadFileToString(AFileName);
  SetCodePage(Result, CP_UTF8, False);
end;

{ From the character at A to the one at B, dragged with the left button. }
procedure TMainFormTest.DragOver(A, B: Integer);
var
  P, Q: TRect;
begin
  P := F.View.CharRect(A);
  Q := F.View.CharRect(B);
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], P.Left + 1, P.Top + 5);
  TViewAccess(F.View).MouseMove([ssLeft], Q.Right - 1, Q.Top + 5);
  TViewAccess(F.View).MouseUp(mbLeft, [], Q.Right - 1, Q.Top + 5);
end;

procedure TMainFormTest.CtrlCCopiesTheTextMarked;
var
  Key: Word;
  From: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.OnCopyText := @Copied;
  F.View.GotoPos(5000);
  From := F.View.Position;
  AssertFalse('nothing marked: nothing to copy', F.actCopy.Enabled);
  Key := VK_C;
  F.View.OnKeyDown(F.View, Key, [ssCtrl]);
  AssertEquals('the key is taken', 0, Key);
  AssertEquals(0, FCopyCount);
  AssertEquals('and says what to do', rsNothingSelected, F.StatusLabel.Caption);
  DragOver(From + 2, From + 7);
  AssertTrue('marked', F.actCopy.Enabled);
  Key := VK_C;
  F.View.OnKeyDown(F.View, Key, [ssCtrl]);
  AssertEquals('at once, without a window', 1, FCopyCount);
  AssertEquals(UTF8Encode(Copy(F.Session.Doc.Text, From + 3, 6)), FCopied);
  AssertEquals(Format(rsCopied, [6]), F.StatusLabel.Caption);
  // the whole book, with the platform's line breaks
  Key := VK_A;
  F.View.OnKeyDown(F.View, Key, [ssCtrl]);
  F.actCopy.Execute;
  AssertTrue(UTF8Decode(FCopied) = WithLineEndings(F.Session.Doc.Text));
  // Esc lets go, before it does anything else
  F.SetFullScreen(True);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertFalse(F.View.HasSelection);
  AssertFalse(F.actCopy.Enabled);
  AssertTrue('full screen stays for the next Esc', F.IsFullScreen);
  Key := VK_ESCAPE;
  F.View.OnKeyDown(F.View, Key, []);
  AssertFalse(F.IsFullScreen);
end;

procedure TMainFormTest.PageMenuActsOnTheTextMarked;
var
  From: Integer;
  Marked: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  From := F.View.Position;
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertFalse('nothing marked: nothing to look for', F.MenuFindSelection.Visible);
  DragOver(From + 3, From + 6);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertTrue(F.MenuFindSelection.Visible);
  Marked := UTF8Encode(F.View.SelectedText);
  AssertEquals(4, Length(UTF8Decode(Marked)));
  F.RegexButton.Down := True;
  F.MenuFindSelection.Click;
  AssertTrue('the bar, with it', F.FindBar.Visible);
  AssertEquals(Marked, F.FindBox.Text);
  // begun at the end of the paragraph before; this one's text comes after two blanks
  From := F.Session.Doc.ParaStart(F.Session.Doc.ParaAt(F.View.Position) + 1);
  F.View.GotoPos(From - 1);
  Marked := UTF8Encode(Copy(F.Session.Doc.Text, From + 3, 4));
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft], F.View.CharRect(From - 2).Right,
    F.View.CharRect(From - 2).Top + 5);
  TViewAccess(F.View).MouseMove([ssLeft], F.View.CharRect(From + 5).Right - 1,
    F.View.CharRect(From + 5).Top + 5);
  TViewAccess(F.View).MouseUp(mbLeft, [], 0, 0);
  AssertTrue('the break first', F.View.SelectedText[1] = #10);
  F.MenuFindSelection.Click;
  AssertEquals(Marked, F.FindBox.Text);
  AssertFalse('as it stands, no pattern', F.RegexButton.Down);
  AssertTrue('found', F.SearchList.Items.Count > 0);
  F.CloseBook;
  AssertFalse('no book, nothing marked', F.actCopy.Enabled);
end;

{ Where clicks turn pages, one that extends the mark or lets go of it does not. }
procedure TMainFormTest.ShiftAndMarkedTextDoNotTurn;
var
  Place, X, Y: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  TurnByClicks;
  F.OnInFront := @InFront;
  FInFront := True;
  F.View.GotoPos(5000);
  Place := F.View.Position;
  X := F.View.Width div 2;
  Y := F.View.Height div 2;
  F.View.SelectAll;
  ClickPage(50);
  AssertEquals('it only let go', Place, F.View.Position);
  AssertFalse(F.View.HasSelection);
  TViewAccess(F.View).MouseDown(mbLeft, [ssLeft, ssShift], X, Y);
  TViewAccess(F.View).MouseUp(mbLeft, [ssShift], X, Y);
  AssertEquals('Shift extends', Place, F.View.Position);
  F.View.ClearSelection;
  ClickPage(50);
  AssertTrue('a plain click turns', F.View.Position > Place);
end;

procedure TMainFormTest.ReadingAloudBeginsWherePointed;
var
  From, Next: Integer;
  Cell: TRect;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  From := F.View.Position;
  // the menu is not popped up here, only asked where it is about
  Cell := F.View.CharRect(From + 40);
  F.MenuPlaceAt(F.View, Point(Cell.Left + 1, Cell.Top + 5));
  F.MenuSpeakHere.Click;
  AssertEquals('the character pointed at', From + 40, F.Speech.ChunkStart);
  AssertEquals('the page stays', From, F.View.Position);
  DragOver(From + 7, From + 12);
  F.MenuPlaceAt(F.View, Point(Cell.Left + 1, Cell.Top + 5));
  F.MenuSpeakHere.Click;
  AssertEquals('what is marked comes first', From + 7, F.Speech.ChunkStart);
  F.View.ClearSelection;
  F.MenuPlaceAt(F.View, Point(-1, -1));
  F.MenuSpeakHere.Click;
  AssertEquals('the menu key: the page', From, F.Speech.ChunkStart);
  F.actSpeak.Execute;   // stops it
  // a line cut by the top of the page is not read from, nor is a bookmark put in it
  AssertTrue(F.View.ScrollPixels(1));
  Next := F.View.PageStart;
  AssertTrue(Next > F.View.Position);
  F.actSpeak.Execute;
  AssertEquals('the first line in full view', Next, F.Speech.ChunkStart);
  AssertTrue(F.AddBookmarkHere);
  AssertEquals(Next, F.Session.Bookmarks[0].Position);
end;

{ Frames tell the window of a move now and then only; a book closed in between keeps the place
  the reader was at. }
procedure TMainFormTest.TheLastPlaceIsKeptWhenAScrollIsCutOff;
var
  S: TReaderSettings;
  Place, I: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  S := F.Settings;
  S.AutoTurnMode := 'scroll';
  S.AutoScrollSpeed := 60;
  F.ApplySettings(S);
  F.View.GotoPos(5000);
  Place := F.View.Position;
  F.actAutoTurn.Execute;
  I := 0;
  while F.View.Position = Place do
  begin
    F.View.StepFrame(0.02);
    Inc(I);
    AssertTrue(I < 1000);
  end;
  Place := F.View.Position;
  F.CloseBook;
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals(Place, F.View.Position);
end;

procedure TMainFormTest.SaveAsWritesUtf8;
const
  Bom = #$EF#$BB#$BF;
var
  Target: string;
  Bytes, Expected: RawByteString;
begin
  // a BOM, CR LF, a lone CR, a tab: what the reader normalizes, and so what it saves
  WriteFile(FDir + 'mixed.txt', Bom + UTF8Encode(UnicodeString('甲'#13#10'乙'#13'丙'#9'丁')));
  AssertTrue(F.OpenBookFile(FDir + 'mixed.txt'));
  Target := FDir + 'saved.txt';
  AssertTrue(F.SaveBookAs(Target));
  Bytes := Utf8FileText(Target);
  AssertTrue('no byte order mark', Copy(Bytes, 1, 3) <> Bom);
  Expected := UTF8Encode(UnicodeString('甲' + LineEnding + '乙' + LineEnding + '丙 丁'));
  AssertTrue('the normalized text, the platform''s line breaks', Bytes = Expected);
  AssertEquals('said in the status line', Format(rsSavedAs, ['saved.txt']), F.StatusLabel.Caption);
  AssertFalse('no notice', F.NoticeBar.Visible);
  AssertFalse('no temporary file left', FileExists(Target + '.tmp'));
  AssertFalse('nor a backup', FileExists(Target + '.bak'));
  // a whole book
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.SaveBookAs(Target));
  AssertTrue('the book''s text as UTF-8',
    UTF8Decode(Utf8FileText(Target)) = UnicodeStringReplace(F.Session.Doc.Text, #10, LineEnding,
      [rfReplaceAll]));
  AssertEquals('the book''s own file is untouched', BookText(300), ReadFileToString(FBook));
end;

{ Saved over the file being read: the next open knows it by its path, reads it as UTF-8, and has
  the same text, the place and the bookmarks where they were. }
procedure TMainFormTest.SaveAsOverTheOpenBookKeepsThePlace;
var
  Place: Integer;
  Text: UnicodeString;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  Place := F.View.Position;
  AssertTrue(F.AddBookmarkHere);
  AssertTrue(F.SaveBookAs(FBook));
  AssertTrue('the file is the saved text', UTF8Decode(Utf8FileText(FBook))
    = UnicodeStringReplace(F.Session.Doc.Text, #10, LineEnding, [rfReplaceAll]));
  F.CloseBook;
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('the place, after closing and opening again', Place, F.View.Position);
  AssertEquals('the bookmark', 1, Length(F.Session.Bookmarks));
  AssertEquals(Place, F.Session.Bookmarks[0].Position);
  F.CloseBook;
  AssertEquals('one book in the library', 1, F.RecentList.Count);
  // read in another encoding and saved over itself: UTF-8 from then on, the same text
  AssertTrue(F.OpenBookFile(FBook));
  F.EncGBK.Click;   // UTF-8 bytes read as GBK: another text
  AssertEquals('gbk', F.Session.Book.Encoding);
  F.View.GotoPos(3000);
  Place := F.View.Position;
  Text := F.Session.Doc.Text;
  AssertTrue(F.SaveBookAs(FBook));
  AssertEquals('the book is UTF-8 now', 'utf-8', F.Session.Book.Encoding);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertTrue('and its menu says so', F.EncUTF8.Checked);
  F.CloseBook;
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue('the same text', F.Session.Doc.Text = Text);
  AssertEquals('the same place', Place, F.View.Position);
end;

procedure TMainFormTest.SaveAsFailureIsANotice;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse(F.SaveBookAs(FDir + 'missing' + PathDelim + 'saved.txt'));
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals('it says the save failed', 1,
    Pos(Format(rsSaveFailed, ['']), F.NoticeBar.Message));
  AssertFalse('no folder made', DirectoryExists(FDir + 'missing'));
  AssertEquals('the book is as it was', BookText(300), ReadFileToString(FBook));
  AssertTrue('still reading', F.View.HasDoc);
end;

procedure TMainFormTest.CopyAndSaveNeedABook;
begin
  AssertTrue('the page menu has them', F.MenuCopy.Action = F.actCopy);
  AssertTrue(F.MenuSelectAll.Action = F.actSelectAll);
  AssertTrue(F.MenuSaveAs.Action = F.actSaveAs);
  AssertEquals('复制', F.MenuCopy.Caption);
  AssertEquals('另存为 UTF-8…', F.MenuSaveAs.Caption);
  AssertTrue('they do something', Assigned(F.actCopy.OnExecute)
    and Assigned(F.actSaveAs.OnExecute));
  AssertFalse('the recent page: no copy', F.actCopy.Enabled);
  AssertFalse(F.actSelectAll.Enabled);
  AssertFalse('nor save as', F.actSaveAs.Enabled);
  AssertFalse(F.MenuCopy.Enabled);
  AssertFalse(F.MenuSaveAs.Enabled);
  AssertFalse('nothing to save', F.SaveBookAs(FDir + 'x.txt'));
  AssertFalse(FileExists(FDir + 'x.txt'));
  AssertTrue(F.OpenBookFile(FBook));
  AssertFalse('no text marked yet', F.actCopy.Enabled);
  AssertTrue(F.actSelectAll.Enabled);
  F.actSelectAll.Execute;
  AssertTrue(F.actCopy.Enabled);
  AssertTrue(F.actSaveAs.Enabled);
  AssertTrue(F.MenuCopy.Enabled);
  AssertTrue(F.MenuSaveAs.Enabled);
  F.CloseBook;
  AssertFalse(F.actCopy.Enabled);
  AssertFalse(F.actSaveAs.Enabled);
  // the save dialog
  AssertEquals(rsSaveAsTitle, F.SaveDlg.Title);
  AssertEquals(rsSaveAsFilter, F.SaveDlg.Filter);
  AssertEquals('txt', F.SaveDlg.DefaultExt);
  AssertTrue('asks before replacing a file', ofOverwritePrompt in F.SaveDlg.Options);
end;

{ --- Phase-3 Task 12: what phase 2's final review left for phase 3 (M5-M8, M13, T9, T11), and
  the rule that a command working everywhere has no key that types. --- }

const
  ProbeFailure = 'Out of memory';

type
  { The main form with some of its steps watched or made to fail: the open it asks the session for
    raises, as one out of memory would -- before the session has the new book (RaiseOnOpen) or
    after (RaiseAfterOpen, out of memory building its chapters); the search notes the pointer
    while it runs; the save-as question notes the file offered and answers SaveAnswer, taking
    it as offered, with no dialog. }
  TProbedMainForm = class(TMainForm)
  protected
    function OpenInSession(const APath: string; out AError: TSessionError): Boolean; override;
    function FindHits(const AQuery: UnicodeString; ARegex: Boolean; out AHits: TSearchHits;
      out ATruncated: Boolean; out AError: string): Boolean; override;
    function ChooseSaveFile(var AFileName: string): Boolean; override;
  public
    RaiseOnOpen: Boolean;
    RaiseAfterOpen: Boolean;
    CursorWhileFinding: TCursor;
    OfferedSaveFile: string;
    SaveAnswer: Boolean;
  end;

function TProbedMainForm.OpenInSession(const APath: string; out AError: TSessionError): Boolean;
begin
  if RaiseOnOpen then
    raise Exception.Create(ProbeFailure);
  Result := inherited OpenInSession(APath, AError);
  if RaiseAfterOpen then
    raise Exception.Create(ProbeFailure);
end;

function TProbedMainForm.FindHits(const AQuery: UnicodeString; ARegex: Boolean;
  out AHits: TSearchHits; out ATruncated: Boolean; out AError: string): Boolean;
begin
  CursorWhileFinding := Screen.Cursor;
  Result := inherited FindHits(AQuery, ARegex, AHits, ATruncated, AError);
end;

function TProbedMainForm.ChooseSaveFile(var AFileName: string): Boolean;
begin
  OfferedSaveFile := AFileName;
  Result := SaveAnswer;
end;

{ M5: a search shows its results in front, but they are never the tab the sidebar keeps: the
  next start opens on the chapters or the bookmarks, whichever was chosen last. }
procedure TMainFormTest.SearchTabIsNotRemembered;
var
  S: TReaderSettings;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.ShowSideTab(1);
  AssertEquals(1, F.Settings.SidebarTab);
  AssertTrue(F.RunSearch('段', False));
  AssertEquals('a search shows its results', 2, F.SideTabs.TabIndex);
  AssertTrue(F.SearchList.Visible);
  AssertEquals('they are not kept', 1, F.Settings.SidebarTab);
  // the look changing (the settings dialog) leaves them in front
  S := F.Settings;
  S.FontSize := S.FontSize + 2;
  F.ApplySettings(S);
  AssertEquals('still the results', 2, F.SideTabs.TabIndex);
  AssertTrue(F.SearchList.Visible);
  AssertFalse(F.BookmarkList.Visible);
  F.SideTabs.TabIndex := 0;   // a click on the chapters
  AssertEquals(0, F.Settings.SidebarTab);
  F.SideTabs.TabIndex := 2;   // and on the results
  AssertEquals(0, F.Settings.SidebarTab);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertTrue(F.View.HasDoc);
  AssertEquals('the chapters, chosen last', 0, F.SideTabs.TabIndex);
  AssertTrue(F.TocList.Visible);
  AssertFalse(F.SearchList.Visible);
  // a settings file that an older build wrote with the results kept: the chapters
  FreeAndNil(F);
  AssertTrue(LoadSettings(SettingsFileName, S) = jlOk);
  S.SidebarTab := 2;
  SaveSettings(SettingsFileName, S);
  F := TSpeechMainForm.Create(nil);
  AssertEquals(0, F.SideTabs.TabIndex);
  AssertTrue(F.TocList.Visible);
  AssertFalse(F.SearchList.Visible);
  AssertEquals(0, F.Settings.SidebarTab);
  AssertTrue(LoadSettings(SettingsFileName, S) = jlOk);
  AssertEquals('and the file is put right', 0, S.SidebarTab);
end;

{ M6: a bookmark another copy removed leaves the list when renaming or deleting it finds it
  gone, instead of staying there for the key to do nothing. }
procedure TMainFormTest.BookmarkGoneElsewhereLeavesTheList;

  procedure RemoveElsewhere(APos: Integer);
  var
    Other: TLibrary;
    Rec: TBookRecord;
    Marks: TBookmarks;
    I: Integer;
  begin
    Other := TLibrary.Create(LibraryFileName);
    try
      Rec := Other.Recent(1)[0];
      Marks := Other.Bookmarks(Rec);
      for I := 0 to High(Marks) do
        if Marks[I].Position = APos then
          AssertTrue(Other.RemoveBookmark(Rec, Marks[I].Id));
      Other.Save;
    finally
      Other.Free;
    end;
    // this window's next save reads the file: the bookmark goes from its library
    F.View.NextPage;
    F.SaveTimerTimer(F.SaveTimer);
    Marks := F.Session.Bookmarks;
    for I := 0 to High(Marks) do
      AssertTrue('gone from this window''s library', Marks[I].Position <> APos);
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(1000);  AssertTrue(F.AddBookmarkHere);
  F.View.GotoPos(5000);  AssertTrue(F.AddBookmarkHere);
  F.View.GotoPos(9000);  AssertTrue(F.AddBookmarkHere);
  RemoveElsewhere(1000);
  AssertEquals('the list does not know yet', 3, F.BookmarkList.Count);
  AssertFalse('renaming it finds it gone', F.RenameBookmarkAt(0, '雨夜'));
  AssertEquals('the list follows', 2, F.BookmarkList.Count);
  AssertEquals(0, F.BookmarkList.ItemIndex);
  F.GoToBookmarkAt(0);
  AssertEquals('the first row is the next one', 5000, F.View.Position);
  RemoveElsewhere(9000);
  AssertEquals(2, F.BookmarkList.Count);
  AssertFalse('deleting it finds it gone', F.DeleteBookmarkAt(1));
  AssertEquals(1, F.BookmarkList.Count);
  AssertEquals('the row now at that index, or the last', 0, F.BookmarkList.ItemIndex);
  F.GoToBookmarkAt(0);
  AssertEquals(5000, F.View.Position);
end;

{ M7: an open that raises (out of memory on a very large file) is a failed open like any other:
  the book being read is back on the page where it was, the reason in the status line. }
procedure TMainFormTest.OpenThatRaisesKeepsTheBookOnScreen;
var
  P: TProbedMainForm;
begin
  FreeAndNil(F);
  P := TProbedMainForm.Create(nil);
  F := P;
  WriteFile(FDir + 'other.txt', BookText(50));
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('段', False));
  F.View.GotoPos(5000);
  P.RaiseOnOpen := True;
  AssertFalse(F.OpenBookFile(FDir + 'other.txt'));
  AssertTrue('the view still shows the book', F.View.HasDoc);
  AssertEquals('at its place', 5000, F.View.Position);
  AssertTrue('on the reading page', F.View.Visible);
  AssertFalse(F.RecentList.Visible);
  AssertEquals('the same book', 'book', F.Session.Book.Title);
  AssertEquals('book · TyReader', F.Caption);
  AssertEquals('the reason', Format(rsOpenFailed, [ProbeFailure]), F.StatusLabel.Caption);
  AssertEquals('its hits stay', 300, Length(F.SearchHits));
  AssertEquals(1, F.View.HighlightLength);
  // without a book open: the recent page, the book not taken for missing
  F.CloseBook;
  AssertFalse(F.OpenBookFile(FBook));
  AssertFalse(F.View.HasDoc);
  AssertTrue(F.RecentList.Visible);
  AssertEquals('TyReader', F.Caption);
  AssertEquals(Format(rsOpenFailed, [ProbeFailure]), F.StatusLabel.Caption);
  AssertEquals('its file is there', 0, Pos(rsRecentFileMissing, F.RecentList.Items[0]));
  P.RaiseOnOpen := False;
  AssertTrue('the next open works', F.OpenBookFile(FBook));
  // the session had taken the new book when the error came: that book is the one open, and
  // the page, the sidebar and the title are its own
  AssertTrue(F.RunSearch('段', False));
  P.RaiseAfterOpen := True;
  AssertFalse(F.OpenBookFile(FDir + 'other.txt'));
  AssertEquals('other', F.Session.Book.Title);
  AssertTrue(F.View.HasDoc);
  AssertEquals('its text', F.Session.Doc.Length, F.View.TextLength);
  AssertEquals('other · TyReader', F.Caption);
  AssertEquals('its chapters', Length(F.Session.Toc), F.TocList.Count);
  AssertEquals('the other book''s hits are gone', 0, Length(F.SearchHits));
  AssertEquals(0, F.View.HighlightLength);
  AssertEquals(Format(rsOpenFailed, [ProbeFailure]), F.StatusLabel.Caption);
end;

{ M8: the window coming to the front reads the library again but looks for no file. A book's file
  is looked for once, when the recent page first lists it, and then known from opening it. }
procedure TMainFormTest.RecentFilesAreLookedForOnce;
var
  Other: TLibrary;
  Second: string;

  function Missing(const ATitle: string): Boolean;
  var
    I: Integer;
  begin
    for I := 0 to F.RecentList.Count - 1 do
      if Pos(ATitle, F.RecentList.Items[I]) = 1 then   // 'book' and 'second': neither starts the other
        Exit(Pos(rsRecentFileMissing, F.RecentList.Items[I]) > 0);
    Fail('no row for ' + ATitle);
    Result := False;
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  AssertFalse(Missing('book'));
  DeleteFile(FBook);
  F.OnActivate(F);
  AssertFalse('the window coming to the front looks for no file', Missing('book'));
  F.RecentList.ItemIndex := 0;
  F.MenuRecentOpen.Click;
  AssertFalse(F.Session.IsOpen);
  AssertTrue('opening it found it gone', Missing('book'));
  WriteFile(FBook, BookText(300));
  F.OnActivate(F);
  AssertTrue('as it was last found', Missing('book'));
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  AssertFalse('opened: it is there', Missing('book'));
  // a book another copy opened: not looked for when the window comes to the front, but when the
  // page shows next
  Second := FDir + 'second.txt';
  WriteFile(Second, BookText(50));
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertNotNull(Other.OpenBook(Second, Now));
    Other.Save;
  finally
    Other.Free;
  end;
  DeleteFile(Second);
  F.OnActivate(F);
  AssertEquals('listed', 2, F.RecentList.Count);
  AssertFalse('not looked for at the front', Missing('second'));
  AssertTrue(F.OpenBookFile(FBook));
  F.CloseBook;
  AssertTrue('looked for when the page showed', Missing('second'));
  AssertFalse(Missing('book'));
end;

{ M13: the three sidebar lists read a left click alike: the press selected a row, and a release
  on that row goes there; one on another row, or of another button, goes nowhere. Through the
  lists' own OnMouseUp. }
procedure TMainFormTest.SideListClicksGoToTheRowPressed;

  procedure Release(AList: TTyListBox; AButton: TMouseButton; ARow: Integer);
  var
    R: TRect;
  begin
    R := AList.ItemRect(ARow);
    AssertTrue(AList.Name + ': row ' + IntToStr(ARow) + ' is in view', R.Bottom > R.Top);
    AList.OnMouseUp(AList, AButton, [], (R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2);
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  F.TocList.ItemIndex := 5;
  Release(F.TocList, mbLeft, 2);
  AssertEquals('chapters: released on another row', 0, F.View.Position);
  Release(F.TocList, mbMiddle, 5);
  AssertEquals('chapters: another button', 0, F.View.Position);
  Release(F.TocList, mbLeft, 5);
  AssertEquals(F.Session.Toc[5].Position, F.View.Position);
  F.View.GotoPos(1000);  AssertTrue(F.AddBookmarkHere);
  F.View.GotoPos(5000);  AssertTrue(F.AddBookmarkHere);
  F.View.GotoStart;
  F.BookmarkList.ItemIndex := 1;
  Release(F.BookmarkList, mbLeft, 0);
  AssertEquals('bookmarks: released on another row', 0, F.View.Position);
  Release(F.BookmarkList, mbRight, 1);
  AssertEquals('bookmarks: another button', 0, F.View.Position);
  Release(F.BookmarkList, mbLeft, 1);
  AssertEquals(5000, F.View.Position);
  F.View.GotoStart;
  AssertTrue(F.RunSearch('段', False));
  AssertEquals(0, F.CurrentHit);
  F.SearchList.ItemIndex := 4;
  Release(F.SearchList, mbLeft, 3);
  AssertEquals('hits: released on another row', 0, F.CurrentHit);
  Release(F.SearchList, mbRight, 4);
  AssertEquals('hits: another button', 0, F.CurrentHit);
  Release(F.SearchList, mbLeft, 4);
  AssertEquals(4, F.CurrentHit);
  AssertEquals(F.SearchHits[4].Position, F.View.Position);
end;

{ T11: a book given at start-up that cannot be opened leaves the window on the recent page, with
  its list built. }
procedure TMainFormTest.StartupWithAFailedBookBuildsTheList;
begin
  StartupBookPath := FDir + 'nope.txt';
  try
    F := TSpeechMainForm.Create(nil);
    AssertFalse(F.View.HasDoc);
    AssertTrue(F.RecentList.Visible);
    AssertTrue('the list was built', F.RecentRefreshes >= 1);
    AssertEquals(RecentEmptyRow, F.RecentList.Items[0]);
    AssertTrue('the reason is shown', F.StatusLabel.Caption <> '');
  finally
    StartupBookPath := '';
  end;
end;

{ T9: a search that stopped at MaxSearchHits says so in its count. }
procedure TMainFormTest.TruncatedCountHasAPlus;
begin
  WriteFile(FDir + 'many.txt', StringOfChar('a', MaxSearchHits + 100));
  AssertTrue(F.OpenBookFile(FDir + 'many.txt'));
  AssertTrue(F.RunSearch('a', False));
  AssertEquals(MaxSearchHits, Length(F.SearchHits));
  AssertEquals(Format('1 / %d+', [MaxSearchHits]), F.FindCountLabel.Caption);
  F.FindNext;
  AssertEquals(Format('2 / %d+', [MaxSearchHits]), F.FindCountLabel.Caption);
end;

{ T9: the first hit of a new search, reached round the end of the book, says so. }
procedure TMainFormTest.SearchWrappingToTheFirstHitSaysSo;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.RunSearch('第1段', False));   // in the first paragraph only
  AssertEquals(1, Length(F.SearchHits));
  AssertTrue('found ahead: nothing said', F.StatusLabel.Caption <> rsSearchWrapped);
  F.View.GotoPos(F.View.TextLength div 2);
  AssertTrue(F.RunSearch('第1段', False));
  AssertEquals(0, F.CurrentHit);
  AssertEquals(F.SearchHits[0].Position, F.View.Position);
  AssertEquals('round the end', rsSearchWrapped, F.StatusLabel.Caption);
end;

{ T9: the pointer is the hourglass while the search runs, and as it was before once it is done,
  whether the pattern compiled or not. }
procedure TMainFormTest.SearchShowsTheHourglass;
var
  P: TProbedMainForm;
begin
  FreeAndNil(F);
  P := TProbedMainForm.Create(nil);
  F := P;
  AssertTrue(F.OpenBookFile(FBook));
  Screen.Cursor := crCross;   // whatever it was before
  try
    P.CursorWhileFinding := crDefault;
    AssertTrue(F.RunSearch('段', False));
    AssertEquals('the hourglass while it ran', Ord(crHourGlass), Ord(P.CursorWhileFinding));
    AssertEquals('then as it was', Ord(crCross), Ord(Screen.Cursor));
    P.CursorWhileFinding := crDefault;
    AssertFalse(F.RunSearch('(', True));
    AssertEquals('a pattern that does not compile', Ord(crHourGlass), Ord(P.CursorWhileFinding));
    AssertEquals(Ord(crCross), Ord(Screen.Cursor));
  finally
    Screen.Cursor := crDefault;
  end;
end;

{ Controller's ruling (Task 11): a command that works wherever the focus is gets no key that
  types or edits in the find box, even from a settings file edited by hand; a reading command,
  whose keys act on the page only, may have it. }
procedure TMainFormTest.TypingKeysAreNoGlobalShortcuts;
var
  Msg: TLMKey;
  Expected: Integer;
begin
  SetShortcuts(cmFind, [VK_K, ShortCut(VK_K, [ssCtrl]), VK_DELETE]);
  AssertEquals('find keeps Ctrl+K', ShortCut(VK_K, [ssCtrl]), F.actFind.ShortCut);
  AssertEquals('and nothing else', 0, F.actFind.SecondaryShortCuts.Count);
  AssertEquals('查找 (Ctrl+K)', F.FindButton.Hint);
  SetShortcuts(tyreader.commands.cmExit, [VK_Q]);
  AssertEquals('exit has no key', 0, F.actExit.ShortCut);
  AssertEquals(rsCmdExit, F.ShortcutHint(tyreader.commands.cmExit));
  AssertTrue(F.OpenBookFile(FBook));
  F.actFind.Execute;
  Msg := Default(TLMKey);
  Msg.Msg := LM_KEYDOWN;
  Msg.CharCode := VK_K;
  AssertFalse('K is the find box''s', F.IsShortcut(Msg));
  Msg.CharCode := VK_DELETE;
  AssertFalse('so is Del', F.IsShortcut(Msg));
  SetShortcuts(cmNextPage, [VK_K]);
  Expected := PageAfter(5000, cmNextPage);
  AssertEquals('K is free for the page', 0, PressOnPage(VK_K, []));
  AssertEquals(Expected, F.View.Position);
end;

{ --- The phase-3 final review's fixes: I1 and Minors 1-6. --- }

{ A scroll bar that fades while idle, left idle for 3 s by TyControls' own seam: time for a fade
  in that was due, the idle time and the fade out after it. }
procedure FadeOut(ABar: TTyScrollBar);
var
  I: Integer;
begin
  for I := 1 to 30 do
    ABar.AutoHideTick(100);
end;

{ Where the scroll bar's thumb is when it is at the view's place. }
function ThumbAtPage(AForm: TMainForm): Integer;
begin
  Result := Round(AForm.View.Progress * 10000);
end;

{ I1: a scroll bar that has faded out stays out while the page turns itself, its thumb going with
  the page all the while (SetPositionSnapped without waking it); the pointer on the bar brings it
  and keeps it, and once the pointer is gone it fades and stays out again. }
procedure TMainFormTest.AutoTurnLeavesAFadedScrollBarFaded;
var
  I, Moves, Before: Integer;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue('the default: shown, fading while idle',
    F.ReadScroll.Visible and (F.ReadScroll.AutoHide = sbahAuto));
  FadeOut(F.ReadScroll);
  AssertEquals('faded out', 0, F.ReadScroll.FadeLevel, 0);
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  Moves := 0;
  for I := 1 to 8 do
  begin
    Before := ThumbAtPage(F);
    F.View.AutoTurnStep(4000);
    if ThumbAtPage(F) <> Before then
      Inc(Moves);
    AssertEquals('the thumb with the page, step ' + IntToStr(I), ThumbAtPage(F),
      F.ReadScroll.Position);
    F.ReadScroll.AutoHideTick(100);
  end;
  AssertTrue('the thumb had somewhere to go (' + IntToStr(Moves) + ' moves)', Moves >= 4);
  AssertEquals('still faded out', 0, F.ReadScroll.FadeLevel, 0);
  // the pointer on the bar: it comes, and stays while the page goes on turning
  F.ReadScroll.Perform(CM_MOUSEENTER, 0, 0);
  try
    for I := 1 to 3 do
    begin
      F.View.AutoTurnStep(4000);
      F.ReadScroll.AutoHideTick(100);
    end;
    AssertEquals('following while it is there', ThumbAtPage(F), F.ReadScroll.Position);
    FadeOut(F.ReadScroll);
    AssertEquals('shown while the pointer is on it', 1, F.ReadScroll.FadeLevel, 0.001);
  finally
    F.ReadScroll.Perform(CM_MOUSELEAVE, 0, 0);
  end;
  FadeOut(F.ReadScroll);
  AssertEquals('the pointer gone, it fades', 0, F.ReadScroll.FadeLevel, 0);
  for I := 1 to 3 do
  begin
    F.View.AutoTurnStep(4000);
    F.ReadScroll.AutoHideTick(100);
  end;
  AssertEquals('and stays out', 0, F.ReadScroll.FadeLevel, 0);
  AssertEquals('its thumb still with the page', ThumbAtPage(F), F.ReadScroll.Position);
  F.actAutoTurn.Execute;
  AssertFalse(F.View.AutoTurning);
  AssertEquals('stopped: the thumb at the page''s place', ThumbAtPage(F), F.ReadScroll.Position);
  AssertEquals('stopping is no use of the bar', 0, F.ReadScroll.FadeLevel, 0);
end;

{ I1: a bar showing when auto turning starts -- a key turned the page just before -- fades as it
  would with the page standing still, though every step would move its thumb; one that never
  fades has its thumb go with the page. }
procedure TMainFormTest.AutoTurnLetsAShownScrollBarFade;
var
  I: Integer;
  S: TReaderSettings;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.NextPage;   // the user's move: the thumb with it, the bar in use
  AssertEquals('shown', 1, F.ReadScroll.FadeLevel, 0.001);
  AssertEquals(ThumbAtPage(F), F.ReadScroll.Position);
  F.actAutoTurn.Execute;
  for I := 1 to 30 do
  begin
    F.View.AutoTurnStep(4000);
    F.ReadScroll.AutoHideTick(100);
  end;
  AssertTrue('still turning', F.View.AutoTurning);
  AssertEquals('faded out while the page turned itself', 0, F.ReadScroll.FadeLevel, 0);
  AssertEquals('its thumb with the page all the same', ThumbAtPage(F), F.ReadScroll.Position);
  S := F.Settings;
  S.ScrollBarMode := 'always';
  F.ApplySettings(S);
  for I := 1 to 3 do
    F.View.AutoTurnStep(4000);
  AssertEquals('a bar that stays follows the page', ThumbAtPage(F), F.ReadScroll.Position);
end;

{ Minor 1: in full screen the sidebar's key brings the sidebar over the page and takes it away, as
  the left edge does, and leaves its setting -- the window's out of full screen -- alone. Brought
  by the key it stays while the pointer is elsewhere, until the pointer has been on it. }
procedure TMainFormTest.SidebarKeyInFullScreenUsesTheOverlay;
var
  T: TDateTime;
  OnDisk: TReaderSettings;
begin
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.Settings.SidebarVisible);
  F.SetFullScreen(True);
  LayOut(F);
  T := Now;
  F.actToggleSidebar.Execute;
  AssertTrue('over the page', F.SidePanel.Visible);
  AssertTrue('as the left edge brings it', F.SidePanel.Align = alNone);
  AssertEquals('the whole height', F.ClientHeight, F.SidePanel.Height);
  AssertTrue('the setting stays', F.Settings.SidebarVisible);
  F.EdgeTick(Point(500, 300), T);
  F.EdgeTick(Point(500, 300), After(T, 2));
  AssertTrue('the pointer elsewhere: it stays', F.SidePanel.Visible);
  F.actToggleSidebar.Execute;
  AssertFalse('the key takes it away', F.SidePanel.Visible);
  AssertTrue(F.Settings.SidebarVisible);
  F.SetFullScreen(False);
  AssertTrue('out of full screen: shown, as set', F.SidePanel.Visible);
  // hidden before full screen: brought over the page all the same, hidden again after
  F.actToggleSidebar.Execute;
  AssertFalse(F.Settings.SidebarVisible);
  F.SetFullScreen(True);
  F.actToggleSidebar.Execute;
  AssertTrue(F.SidePanel.Visible);
  AssertFalse('the setting stays off', F.Settings.SidebarVisible);
  // the pointer on it, then off it: it goes as one the edge brought
  F.EdgeTick(Point(100, 300), After(T, 3));
  F.EdgeTick(Point(500, 300), After(T, 3.3));
  AssertTrue('0.3 s off it', F.SidePanel.Visible);
  F.EdgeTick(Point(500, 300), After(T, 3.6));
  AssertFalse('0.6 s off it: gone', F.SidePanel.Visible);
  F.SetFullScreen(False);
  AssertFalse('out of full screen: hidden, as set', F.SidePanel.Visible);
  AssertTrue(LoadSettings(SettingsFileName, OnDisk) = jlOk);
  AssertFalse('the file says hidden', OnDisk.SidebarVisible);
end;

{ Minor 2: a search in full screen puts its results in front in the sidebar the left edge brings,
  without bringing it over the page (the find bar has the count, the page the hit, which the
  sidebar could cover), and leaves the sidebar's setting alone. }
procedure TMainFormTest.SearchInFullScreenLeavesTheSidebarSetting;
var
  OnDisk: TReaderSettings;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.actToggleSidebar.Execute;
  AssertFalse(F.Settings.SidebarVisible);
  F.SetFullScreen(True);
  AssertTrue(F.RunSearch('段', False));
  AssertEquals('the results in front', 2, F.SideTabs.TabIndex);
  AssertTrue(F.SearchList.Visible);
  AssertFalse('not over the page', F.SidePanel.Visible);
  AssertFalse('the setting stays off', F.Settings.SidebarVisible);
  F.EdgeTick(Point(2, 300), Now);
  AssertTrue('the left edge brings them', F.SidePanel.Visible);
  AssertEquals(2, F.SideTabs.TabIndex);
  F.SetFullScreen(False);
  AssertFalse('out of full screen: hidden, as set', F.SidePanel.Visible);
  AssertTrue(LoadSettings(SettingsFileName, OnDisk) = jlOk);
  AssertFalse('the file says hidden', OnDisk.SidebarVisible);
end;

{ Minor 3: another copy holding the library's lock longer than the timer's saves wait
  (LibrarySaveWaitMs) does not cost the place at the close: closing waits longer. }
procedure TMainFormTest.CloseWaitsLongerForTheLibrary;
var
  Lock: TFileLock;
  Releaser: TLockReleaser;
  Act: TCloseAction;
  Place: Integer;
  Start, Took: QWord;
  Other: TLibrary;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  Place := F.View.Position;
  AssertTrue('the other copy has the lock',
    TFileLock.Acquire(FDir + 'library.json', 100, Lock));
  Releaser := TLockReleaser.Create(Lock, 3000);
  try
    Start := GetTickCount64;
    Act := caHide;
    F.OnClose(F, Act);
    Took := GetTickCount64 - Start;
  finally
    Releaser.WaitFor;
    Releaser.Free;
  end;
  AssertTrue('waited for the other copy (' + IntToStr(Took) + ' ms)', Took >= 2500);
  AssertFalse('no notice', F.NoticeBar.Visible);
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals('the place is saved', Place, Other.Recent(1)[0].Position);
  finally
    Other.Free;
  end;
end;

{ Minor 3: FormClose and FormDestroy both save; a lock held all through is waited for once, at
  the close, and not again at the end. }
procedure TMainFormTest.CloseDoesNotWaitTwice;
var
  Lock: TFileLock;
  Act: TCloseAction;
  Start, Took: QWord;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  F.CloseWaitMs := 1500;   // the real close waits longer; the test need not
  AssertTrue('the other copy has the lock',
    TFileLock.Acquire(FDir + 'library.json', 100, Lock));
  try
    Start := GetTickCount64;
    Act := caHide;
    F.OnClose(F, Act);
    Took := GetTickCount64 - Start;
    AssertTrue('the close waited (' + IntToStr(Took) + ' ms)', Took >= 1400);
    Start := GetTickCount64;
    FreeAndNil(F);   // FormDestroy, and the session freed after it
    Took := GetTickCount64 - Start;
    AssertTrue('the end did not wait again (' + IntToStr(Took) + ' ms)', Took < 1000);
  finally
    Lock.Free;
  end;
end;

{ Minor 4: a save that wrote nothing -- the file cannot be read now -- does not bring back the
  notice the user closed; one that wrote does. }
procedure TMainFormTest.SkippedSaveKeepsTheDismissedNotice;
var
  Said: string;
  Hold: TFileStream;
begin
  AssertTrue(F.OpenBookFile(FBook));
  Said := Format(rsSaveFailed, ['disk full']);
  F.ShowNotice(Said);
  F.NoticeBar.Close;
  AssertFalse(F.NoticeBar.Visible);
  Hold := TFileStream.Create(FDir + 'library.json', fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FDir + 'library.json') then
      Exit;   // nothing to test where the platform does not enforce the hold
    F.View.NextPage;
    F.SaveTimerTimer(F.SaveTimer);   // skipped: nothing written
  finally
    Hold.Free;
  end;
  F.ShowNotice(Said);
  AssertFalse('a save that wrote nothing: still closed', F.NoticeBar.Visible);
  F.SaveTimerTimer(F.SaveTimer);   // written
  F.ShowNotice(Said);
  AssertTrue('one that wrote: said again', F.NoticeBar.Visible);
end;

{ Minor 6: save as offers a name of its own beside the book, so Ctrl+S, Enter, Enter does not
  write over the book being read; its own file can still be chosen
  (SaveAsOverTheOpenBookKeepsThePlace). }
procedure TMainFormTest.SaveAsOffersANameOfItsOwn;
var
  P: TProbedMainForm;
begin
  FreeAndNil(F);
  P := TProbedMainForm.Create(nil);
  F := P;
  AssertTrue(F.OpenBookFile(FBook));
  P.SaveAnswer := False;   // cancelled
  F.actSaveAs.Execute;
  AssertEquals('beside the book, under a name of its own', ExpandFileName(FDir + 'book-UTF8.txt'),
    P.OfferedSaveFile);
  AssertFalse('cancelled: nothing written', FileExists(FDir + 'book-UTF8.txt'));
  P.SaveAnswer := True;    // taken as offered
  F.actSaveAs.Execute;
  AssertTrue('written there', FileExists(FDir + 'book-UTF8.txt'));
  AssertEquals('the book''s own file is untouched', BookText(300), ReadFileToString(FBook));
end;

{ A format whose importer finds every file damaged. }
function BadFormatImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := '';
  AContent.Encoding := AEncoding;
  AContent.FixedEncoding := False;
  AContent.Chapters := nil;
  Result := leBadFormat;
end;

{ A format that fixes its encoding, as UMD and EPUB do. }
function FixedEncodingImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := UTF8Decode(BookText(50));
  AContent.Encoding := beUTF8;
  AContent.FixedEncoding := True;
  AContent.Chapters := nil;
  Result := leNone;
end;

{ Phase-1 M8: the session says what kind of failure it was; the window chooses the words. }
procedure TMainFormTest.BadFormatBookSaysSo;
begin
  WriteFile(FDir + 'broken.bad', 'x');
  RegisterImporter('.bad', @BadFormatImporter);
  try
    AssertFalse(F.OpenBookFile(FDir + 'broken.bad'));
  finally
    UnregisterImporter('.bad');
  end;
  AssertEquals(Format(rsFileBadFormat, ['broken.bad']), F.StatusLabel.Caption);
  AssertTrue('still on the recent page', F.RecentList.Visible);
  AssertEquals('its file is there', 0, Pos(rsRecentFileMissing, F.RecentList.Items[0]));
end;

procedure TMainFormTest.OpenDialogListsEveryFormat;
var
  Exts: TStringArray;
  I: Integer;
begin
  AssertEquals(rsBookFilter, F.OpenDlg.Filter);
  Exts := BookExtensions;
  AssertTrue(Length(Exts) > 0);
  for I := 0 to High(Exts) do
    AssertTrue(Exts[I] + ' is offered', (Pos('*' + Exts[I] + ';', rsBookFilter) > 0) or
      (Pos('*' + Exts[I] + '|', rsBookFilter) > 0));
end;

procedure TMainFormTest.FixedEncodingBookHasNoEncodingMenu;
begin
  WriteFile(FDir + 'fixed.fix', 'x');
  RegisterImporter('.fix', @FixedEncodingImporter);
  try
    AssertTrue(F.OpenBookFile(FDir + 'fixed.fix'));
    F.ViewMenu.OnPopup(F.ViewMenu);
    AssertFalse('the format fixes the encoding', F.EncodingMenu.Enabled);
    F.EncGBK.Click;   // reached anyway: nothing happens
    AssertEquals('auto', F.Session.Book.Encoding);
    AssertTrue('the book is still shown', F.View.HasDoc);
    AssertTrue(F.OpenBookFile(FBook));
    F.ViewMenu.OnPopup(F.ViewMenu);
    AssertTrue('a text file', F.EncodingMenu.Enabled);
  finally
    UnregisterImporter('.fix');
  end;
end;

{ --- speech and simplified/traditional conversion (phase 4, Task 7) --- }

procedure TMainFormTest.UseFakeSpeech(AAvailable: Boolean; const AVoices: array of string);
var
  I: Integer;
begin
  FreeAndNil(F);
  FFake := TFakeSpeech.Create;
  FFake.Unavailable := not AAvailable;
  SetLength(FFake.VoiceList, Length(AVoices));
  for I := 0 to High(AVoices) do
    FFake.VoiceList[I] := AVoices[I];
  NextFakeEngine := FFake;
  F := TSpeechMainForm.Create(nil);
end;

procedure TMainFormTest.SpeakNextChunk;
begin
  F.SpeechTimer.OnTimer(F.SpeechTimer);
  FFake.IsSpeaking := False;
  F.SpeechTimer.OnTimer(F.SpeechTimer);
end;

{ The book of BookText with chapter titles that change under conversion: 第N章　东风. }
function EastWindBook(AParagraphs: Integer): RawByteString;
begin
  Result := StringReplace(BookText(AParagraphs), '夜行', '东风', [rfReplaceAll]);
end;

procedure TMainFormTest.SpeakButtonSitsAfterAutoTurn;
begin
  UseFakeSpeech(True, []);
  AssertTrue('the title bar button', F.SpeakButton.Action = F.actSpeak);
  AssertEquals('volume-2', F.SpeakButton.GlyphName);
  AssertTrue('the font has the glyph', F.LucideIcons.HasGlyph('volume-2'));
  AssertTrue('after the auto turn button, before the mode button',
    (F.AutoTurnButton.Left < F.SpeakButton.Left) and (F.SpeakButton.Left < F.ModeButton.Left));
  AssertEquals('F8', VK_F8, F.actSpeak.ShortCut);
  AssertTrue('shown: the engine is there', F.actSpeak.Visible);
  AssertTrue(F.SpeakButton.Visible);
  AssertFalse('no book, nothing to read', F.actSpeak.Enabled);
  AssertEquals(Format(rsHintWithShortcut, [rsHintSpeakStart, 'F8']), F.SpeakButton.Hint);
  AssertEquals('ticks every 200 ms', 200, F.SpeechTimer.Interval);
  AssertFalse('only while reading', F.SpeechTimer.Enabled);
  AssertTrue(F.OpenBookFile(FBook));
  AssertTrue(F.actSpeak.Enabled);
  AssertFalse(F.SpeakButton.Down);
end;

{ The one main form of this suite with the platform's engine (the others have a fake, so that
  none can make a sound): it is made and asked, never told to speak. }
procedure TMainFormTest.PlatformEngineDecidesTheSpeechCommand;
var
  Engine: TSpeechEngine;
begin
  FreeAndNil(F);
  F := TMainForm.Create(nil);
  AssertTrue('shown until the engine is made', F.actSpeak.Visible);
  F.EnsureSpeechEngine;   // what the first show queues
  Engine := CreatePlatformSpeech;
  try
    AssertEquals('the command is there when the platform has an engine', Engine.Available,
      F.actSpeak.Visible);
    AssertEquals(Engine.Available, F.SpeakButton.Visible);
  finally
    Engine.Free;
  end;
end;

procedure TMainFormTest.SpeakReadsFromTheTopOfThePage;
var
  Doc: TTextDoc;
  P, ParaEnd: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  P := F.View.Position;
  F.actSpeak.Execute;
  AssertTrue('reading', F.Speech.Active);
  AssertEquals('one chunk given', 1, Length(FFake.Spoken));
  Doc := F.Session.Doc;
  ParaEnd := Doc.ParaEnd(Doc.ParaAt(P));
  AssertTrue('the rest of the paragraph the page starts in: ' + UTF8Encode(FFake.Spoken[0]),
    FFake.Spoken[0] = Copy(Doc.Text, P + 1, ParaEnd - P));
  AssertEquals('from the first character of the page', P, F.Speech.ChunkStart);
  AssertEquals('the page stays', P, F.View.Position);
  AssertTrue('the button is down', F.SpeakButton.Down);
  AssertTrue('the action is checked', F.actSpeak.Checked);
  AssertTrue(F.SpeechTimer.Enabled);
  AssertEquals(Format(rsHintWithShortcut, [rsHintSpeakStop, 'F8']), F.SpeakButton.Hint);
  F.actSpeak.Execute;
  AssertFalse('stopped', F.Speech.Active);
  AssertTrue('the engine was stopped', FFake.StopCount > 0);
  AssertFalse(F.SpeakButton.Down);
  AssertFalse(F.actSpeak.Checked);
  AssertFalse(F.SpeechTimer.Enabled);
  AssertEquals(Format(rsHintWithShortcut, [rsHintSpeakStart, 'F8']), F.SpeakButton.Hint);
end;

{ The page stays while the chunk being read starts on it, and goes to the chunk once it starts
  past the last whole line. }
procedure TMainFormTest.SpeechTurnsThePages;
var
  Before, OldEnd, Steps: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(5000);
  Before := F.View.Position;
  F.LastActivity := 0;
  F.actSpeak.Execute;
  Steps := 0;
  repeat
    OldEnd := F.View.PageEnd;
    SpeakNextChunk;
    Inc(Steps);
    AssertTrue('a page is turned in time', Steps < 100);
    AssertTrue('still reading', F.Speech.Active);
    if F.View.Position = Before then
      AssertTrue('a chunk on the page leaves it', F.Speech.ChunkStart < OldEnd);
  until F.View.Position <> Before;
  AssertTrue('turned for a chunk past the page', F.Speech.ChunkStart >= OldEnd);
  AssertTrue('the chunk is on the new page', (F.View.Position <= F.Speech.ChunkStart)
    and (F.Speech.ChunkStart < F.View.PageEnd));
  AssertTrue('the page went on', F.View.Position > Before);
  AssertTrue('a turn made by the reading is not a key pressed', F.LastActivity = 0);
  Steps := Length(FFake.Spoken);
  F.SpeechTimer.OnTimer(F.SpeechTimer);
  AssertEquals('nor a move the reading starts again for', Steps, Length(FFake.Spoken));
end;

{ Review I1: the reading follows a move the user makes while it reads -- at the next tick, not
  inside the move -- and the next chunk leaves the new page where it is. }
procedure TMainFormTest.SpeechFollowsTheReader;
var
  Doc: TTextDoc;
  N: Integer;

  procedure CheckFollows(const AWhat: string);
  var
    P, N, S: Integer;
  begin
    P := F.View.Position;
    N := Length(FFake.Spoken);
    AssertTrue(AWhat + ': still speaking the old place', FFake.IsSpeaking);
    F.SpeechTimer.OnTimer(F.SpeechTimer);
    AssertEquals(AWhat + ': the reading starts again', N + 1, Length(FFake.Spoken));
    S := F.Speech.ChunkStart;
    AssertTrue(AWhat + ': from the new page', (S >= P) and (S < F.View.PageEnd));
    AssertTrue(AWhat + ': with the text there',
      FFake.Spoken[N] = Copy(Doc.Text, S + 1, F.Speech.ChunkEnd - S));
    AssertEquals(AWhat + ': the page stays', P, F.View.Position);
    SpeakNextChunk;
    AssertTrue(AWhat + ': still reading', F.Speech.Active);
    AssertTrue(AWhat + ': on from there', F.Speech.ChunkStart > S);
    AssertEquals(AWhat + ': the next chunk leaves the page there', P, F.View.Position);
  end;

begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  Doc := F.Session.Doc;
  F.actSpeak.Execute;
  F.SpeechTimer.OnTimer(F.SpeechTimer);   // a tick while the first chunk is spoken
  AssertTrue(F.JumpTo('50%'));
  AssertTrue('the jump went far', F.View.Position > Doc.Length div 3);
  CheckFollows('a jump');
  F.actNextPage.Execute;
  CheckFollows('a page turned');
  // a move, then F8 twice before any tick: the reading F8 starts is not started again
  F.actNextPage.Execute;
  F.actSpeak.Execute;
  F.actSpeak.Execute;
  AssertEquals('F8 reads from the page', F.View.Position, F.Speech.ChunkStart);
  N := Length(FFake.Spoken);
  F.SpeechTimer.OnTimer(F.SpeechTimer);
  AssertEquals('once', N, Length(FFake.Spoken));
end;

procedure TMainFormTest.SpeechAndAutoTurnExcludeEachOther;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  F.actAutoTurn.Execute;
  AssertTrue('auto turning started', F.View.AutoTurning);
  AssertFalse('and stopped the reading', F.Speech.Active);
  AssertFalse(F.SpeakButton.Down);
  AssertFalse(F.SpeechTimer.Enabled);
  F.actSpeak.Execute;
  AssertTrue('reading', F.Speech.Active);
  AssertFalse('and auto turning stopped', F.View.AutoTurning);
  AssertEquals('play', F.AutoTurnButton.GlyphName);
end;

{ A tick already queued when the text went away reads nothing: the reader has let go of it. }
procedure TMainFormTest.SwitchingTheTextStopsSpeech;

  procedure CheckStopped(const AWhen: string);
  var
    N: Integer;
  begin
    AssertFalse(AWhen + ': stopped', F.Speech.Active);
    AssertFalse(AWhen + ': the timer too', F.SpeechTimer.Enabled);
    AssertFalse(AWhen + ': the button is up', F.SpeakButton.Down);
    N := Length(FFake.Spoken);
    FFake.IsSpeaking := False;
    F.SpeechTimer.OnTimer(F.SpeechTimer);
    AssertEquals(AWhen + ': nothing more is read', N, Length(FFake.Spoken));
  end;

begin
  WriteFile(FDir + 'other.txt', BookText(50));
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  F.CloseBook;
  CheckStopped('closed');
  AssertFalse('nothing to read on the recent page', F.actSpeak.Enabled);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  AssertTrue(F.OpenBookFile(FDir + 'other.txt'));
  CheckStopped('another book');
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  F.EncGBK.Click;
  CheckStopped('another encoding');
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  F.actConvertTraditional.Execute;
  CheckStopped('converted');
end;

procedure TMainFormTest.NoEngineNoSpeech;
var
  Dlg: TSettingsForm;
  Msg: TLMKey;
begin
  UseFakeSpeech(False, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;   // the engine is made for it, and has no voice
  AssertFalse('no speech command', F.actSpeak.Visible);
  AssertFalse('no button', F.SpeakButton.Visible);
  Msg := Default(TLMKey);
  Msg.Msg := LM_KEYDOWN;
  Msg.CharCode := VK_F8;
  F.IsShortcut(Msg);
  AssertEquals('nothing read', 0, Length(FFake.Spoken));
  AssertFalse(F.Speech.Active);
  AssertFalse(F.SpeechTimer.Enabled);
  Dlg := TSpeechMainForm(F).SettingsDialog;
  try
    AssertFalse('no speech page', Dlg.SpeechPage.TabVisible);
  finally
    Dlg.Free;
  end;
end;

procedure TMainFormTest.SpeechEndSaysSo;
var
  I: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoEnd;
  F.actSpeak.Execute;
  for I := 1 to 100 do
    if F.Speech.Active then
      SpeakNextChunk;
  AssertFalse('stopped at the end', F.Speech.Active);
  AssertEquals(rsSpeechEnded, F.StatusLabel.Caption);
  AssertTrue('a message that passes', F.StatusTimer.Enabled);
  AssertFalse(F.SpeakButton.Down);
  AssertFalse(F.SpeechTimer.Enabled);
  // started at the very end there is nothing to read: said the same way
  F.ShowStatus('');
  F.Speech.Start(F.Session.Doc, F.Session.Doc.Length);
  AssertEquals(rsSpeechEnded, F.StatusLabel.Caption);
end;

{ An engine done with every chunk at once says nothing: the reading stops with a message, the
  pages do not race on. }
procedure TMainFormTest.SilentEngineSaysSo;
var
  I: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  for I := 1 to 3 do
  begin
    FFake.IsSpeaking := False;
    F.SpeechTimer.OnTimer(F.SpeechTimer);
  end;
  AssertFalse(F.Speech.Active);
  AssertEquals(rsSpeechFailed, F.StatusLabel.Caption);
  AssertFalse(F.SpeakButton.Down);
  AssertFalse(F.SpeechTimer.Enabled);
end;

procedure TMainFormTest.SpeechCountsAsReading;
var
  T: TDateTime;
  Before: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  T := Now;
  F.LastActivity := T - 600 / SecsPerDay;   // no key for ten minutes
  Before := F.Session.ReadSeconds;
  F.AccrueReading(True, T);
  AssertEquals('away, and not reading aloud', Before, F.Session.ReadSeconds);
  F.actSpeak.Execute;
  F.AccrueReading(True, T);
  AssertEquals('reading aloud is reading', Before + 1, F.Session.ReadSeconds);
  F.WindowStateChanged(wsMinimized);
  AssertTrue('minimized, it reads on', F.Speech.Active);
  AssertTrue(F.SpeechTimer.Enabled);
  F.WindowStateChanged(wsNormal);
  AssertTrue(F.Speech.Active);
end;

procedure TMainFormTest.ClosingTheWindowStopsSpeech;
var
  Act: TCloseAction;
  Stops: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  Stops := FFake.StopCount;
  Act := caHide;
  F.OnClose(F, Act);
  AssertFalse('stopped while the engine can still be reached', F.Speech.Active);
  AssertTrue(FFake.StopCount > Stops);
  AssertFalse(F.SpeechTimer.Enabled);
  // freeing the window without closing it stops the timer first, too
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  F.FormDestroy(F);
  AssertFalse('the speech timer stopped', F.SpeechTimer.Enabled);
end;

procedure TMainFormTest.SpeechSettingsReachTheEngine;
var
  S: TReaderSettings;
  Dlg: TSettingsForm;
begin
  S := F.Settings;
  S.SpeechRate := 3;
  S.SpeechVolume := 70;
  S.SpeechVoice := 'Voice B';
  F.ApplySettings(S);
  UseFakeSpeech(True, ['Voice A', 'Voice B']);
  F.EnsureSpeechEngine;   // what the first show queues
  AssertEquals('the stored rate as the engine is made', 3, FFake.Rate);
  AssertEquals(70, FFake.Volume);
  AssertEquals('Voice B', FFake.Voice);
  Dlg := TSpeechMainForm(F).SettingsDialog;
  try
    AssertTrue(Dlg.SpeechPage.TabVisible);
    AssertEquals('the default and the two voices', 3, Dlg.VoiceCombo.Items.Count);
    AssertEquals('Voice B', Dlg.VoiceCombo.Text);
    Dlg.RateTrack.Position := -4;
    AssertEquals('the rate at once', -4, FFake.Rate);
    Dlg.VolumeTrack.Position := 35;
    AssertEquals('the volume at once', 35, FFake.Volume);
    Dlg.VoiceCombo.ItemIndex := 0;
    AssertEquals('the default voice', '', FFake.Voice);
    AssertEquals(-4, F.Settings.SpeechRate);
    AssertEquals(35, F.Settings.SpeechVolume);
    AssertEquals('', F.Settings.SpeechVoice);
  finally
    Dlg.Free;
  end;
end;

procedure TMainFormTest.ConvertingKeepsThePlace;
var
  Book: string;
  P: Integer;
begin
  Book := FDir + 'east.txt';
  WriteFile(Book, EastWindBook(300));
  AssertTrue(F.OpenBookFile(Book));
  AssertTrue('no conversion by default', F.actConvertNone.Checked);
  AssertFalse(F.actConvertTraditional.Checked);
  AssertEquals('第1章　东风', F.TocList.Items[0]);
  F.View.GotoPos(5000);
  AssertTrue(F.RunSearch('东风', False));
  AssertTrue(Length(F.SearchHits) > 0);
  F.View.GotoPos(5000);   // the search went to its first hit
  P := F.View.Position;
  F.actConvertTraditional.Execute;
  AssertTrue(F.Session.Conversion = hcTraditional);
  AssertEquals('a setting', 'traditional', F.Settings.HanConversion);
  AssertTrue(F.actConvertTraditional.Checked);
  AssertFalse(F.actConvertNone.Checked);
  AssertTrue(F.View.HasDoc);
  AssertEquals('the place stays', P, F.View.Position);
  AssertTrue('the text is converted', Pos(UnicodeString('東風'), F.Session.Doc.Text) > 0);
  AssertEquals('so are the chapters', '第1章　東風', F.TocList.Items[0]);
  AssertEquals('the hits are gone', 0, Length(F.SearchHits));
  AssertEquals(0, F.SearchList.Count);
  // kept for the next run
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertTrue(F.Session.Conversion = hcTraditional);
  AssertEquals('第1章　東風', F.TocList.Items[0]);
  AssertTrue(F.actConvertTraditional.Checked);
  F.actConvertSimplified.Execute;
  AssertEquals('第1章　东风', F.TocList.Items[0]);
  AssertEquals('simplified', F.Settings.HanConversion);
  F.actConvertNone.Execute;
  AssertTrue(F.Session.Conversion = hcNone);
  AssertTrue(F.actConvertNone.Checked);
end;

{ A bookmark's row shows its excerpt as the text shows now, whatever it was added under. }
procedure TMainFormTest.BookmarkExcerptsFollowTheConversion;
var
  Book: string;
begin
  Book := FDir + 'east.txt';
  WriteFile(Book, EastWindBook(300));
  AssertTrue(F.OpenBookFile(Book));
  F.View.GotoPos(0);
  AssertTrue(F.AddBookmarkHere);
  AssertTrue('the excerpt as stored: ' + F.BookmarkList.Items[0],
    Pos('从', F.BookmarkList.Items[0]) > 0);
  F.actConvertTraditional.Execute;
  AssertTrue('converted: ' + F.BookmarkList.Items[0], Pos('從', F.BookmarkList.Items[0]) > 0);
  AssertEquals(0, Pos('从', F.BookmarkList.Items[0]));
  // one added under traditional at a paragraph's start, shown without conversion
  F.View.GotoPos(F.Session.Doc.ParaStart(F.Session.Doc.ParaAt(5000)));
  AssertTrue(F.AddBookmarkHere);
  AssertTrue('added in traditional: ' + F.BookmarkList.Items[1],
    Pos('從', F.BookmarkList.Items[1]) > 0);
  F.actConvertNone.Execute;
  AssertEquals(2, F.BookmarkList.Count);
  AssertEquals('none in traditional: ' + F.BookmarkList.Items[0], 0,
    Pos('從', F.BookmarkList.Items[0]));
  AssertTrue(Pos('从', F.BookmarkList.Items[0]) > 0);
  AssertEquals('nor in the one added in traditional: ' + F.BookmarkList.Items[1], 0,
    Pos('從', F.BookmarkList.Items[1]));
  AssertTrue(Pos('从', F.BookmarkList.Items[1]) > 0);
  AssertTrue(Pos('开', F.BookmarkList.Items[1]) > 0);
end;

{ The title bar while the book is read aloud: the speech button down. }
procedure TMainFormTest.WritesSpeakingSample;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  AssertTrue(F.SpeakButton.Down);
  SaveWindowSample(F, 'window-speaking-light.png');
  F.actToggleMode.Execute;
  SaveWindowSample(F, 'window-speaking-dark.png');
  AssertTrue(FileExists(LookSampleDir + 'window-speaking-dark.png'));
end;

{ --- the tray, the boss key and the close --- }

const
  KeyCtrlAltB = scCtrl or scAlt or (VK_A + 1);

{ M14: with CloseToTray the close button puts the window in the tray: auto turning stops, the
  place is saved at once, the book stays open (the page is not blanked), the window goes and the
  tray icon comes. Back from the tray, the page is where it was. }
procedure TMainFormTest.CloseToTrayKeepsTheBookOpen;
var
  S: TReaderSettings;
  Act: TCloseAction;
  Place: Integer;
  Other: TLibrary;
  G: TSpeechMainForm;
begin
  G := F as TSpeechMainForm;
  S := F.Settings;
  S.CloseToTray := True;
  F.ApplySettings(S);
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  F.actAutoTurn.Execute;
  AssertTrue(F.View.AutoTurning);
  AssertFalse('no tray icon yet', F.TrayIconShown);
  G.Events := '';
  Act := caFree;   // what a main form's close starts with
  F.OnClose(F, Act);
  AssertTrue('the window is not closed', Act = caNone);
  AssertFalse('auto turning stopped', F.View.AutoTurning);
  AssertFalse(F.AutoTurnButton.Down);
  AssertTrue('the book stays open', F.Session.IsOpen);
  AssertTrue('and on the page', F.View.HasDoc);
  Place := F.View.Position;
  AssertTrue('the window is hidden', F.WindowHidden);
  AssertTrue(G.WindowGone);
  AssertTrue('the tray icon shows', F.TrayIconShown);
  AssertTrue(G.TrayIconOn);
  AssertEquals('the window goes, then the icon comes; no closing save', 'hide;tray on;', G.Events);
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals('the place is saved at once', Place, Other.Recent(1)[0].Position);
  finally
    Other.Free;
  end;
  AssertTrue('the place goes on being saved', F.SaveTimer.Enabled);
  AssertTrue(F.ClockTimer.Enabled);
  // a click on the tray icon brings it back
  F.TrayIcon.OnClick(F.TrayIcon);
  AssertFalse(F.WindowHidden);
  AssertFalse(G.WindowGone);
  AssertTrue(F.View.HasDoc);
  AssertEquals('the page is where it was', Place, F.View.Position);
  AssertFalse('the icon was only for the window in the tray', F.TrayIconShown);
  AssertEquals('hide;tray on;show;tray off;', G.Events);
  AssertFalse('auto turning does not come back by itself', F.View.AutoTurning);
end;

procedure TMainFormTest.ReadingGoesOnInTheTray;
var
  S: TReaderSettings;
  Act: TCloseAction;
begin
  UseFakeSpeech(True, []);
  S := F.Settings;
  S.CloseToTray := True;
  F.ApplySettings(S);
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue(F.WindowHidden);
  AssertTrue('the reading goes on', F.Speech.Active);
  AssertTrue(F.SpeechTimer.Enabled);
  SpeakNextChunk;
  AssertTrue('and on to the next chunk', Length(FFake.Spoken) >= 2);
end;

{ The parked 12 s close and the blank page that waited: a real exit stops every timer, auto
  turning and the reading first, hides the window, and only then saves (and waits). }
procedure TMainFormTest.RealExitStopsEverythingBeforeTheSave;
var
  Act: TCloseAction;
  G: TSpeechMainForm;
  Other: TLibrary;
  Place: Integer;
begin
  UseFakeSpeech(True, []);
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  F.SetFullScreen(True);
  F.actSpeak.Execute;
  F.ShowStatus('x');
  Place := F.View.Position;
  AssertTrue(F.SaveTimer.Enabled and F.ClockTimer.Enabled and F.EdgeTimer.Enabled and
    F.StatusTimer.Enabled and F.SpeechTimer.Enabled);
  G.Events := '';
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue('the close goes on', Act = caFree);
  AssertEquals('nothing running at the save', '', G.RunningAtSave);
  AssertEquals('the window goes before the save', 'hide;save;', G.Events);
  AssertTrue(G.WindowGone);
  AssertFalse('the book is closed', F.Session.IsOpen);
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals('the place is saved', Place, Other.Recent(1)[0].Position);
  finally
    Other.Free;
  end;
end;

{ 退出 is a real exit, also with CloseToTray, also from the tray; the tray icon goes first and
  the boss key is let go of. }
procedure TMainFormTest.ExitCommandIsARealExit;
var
  S: TReaderSettings;
  Act: TCloseAction;
  G: TSpeechMainForm;
begin
  G := F as TSpeechMainForm;
  S := F.Settings;
  S.CloseToTray := True;
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  AssertTrue(F.OpenBookFile(FBook));
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue('in the tray', F.WindowHidden);
  AssertTrue(F.Session.IsOpen);
  AssertEquals(scCtrl or (VK_A + 16), G.FakeHotKey.Held);
  G.Events := '';
  F.actExit.Execute;   // the tray menu's 退出
  AssertFalse('the book is closed', F.Session.IsOpen);
  AssertEquals('the icon goes, then the save', 'tray off;save;', G.Events);
  AssertEquals('the boss key is let go of', 0, G.FakeHotKey.Held);
  AssertFalse(F.SaveTimer.Enabled);
end;

{ The system shutting down while the window is in the tray saves as a real exit does. }
procedure TMainFormTest.EndOfSessionIsARealExit;
var
  S: TReaderSettings;
  Act: TCloseAction;
  Other: TLibrary;
  Place: Integer;
begin
  S := F.Settings;
  S.CloseToTray := True;
  F.ApplySettings(S);
  AssertTrue(F.OpenBookFile(FBook));
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue(F.WindowHidden);
  F.View.GotoPos(9000);   // the reading went on in the tray
  Place := F.View.Position;
  F.SessionEnding(Application);
  AssertFalse('closed as at a real exit', F.Session.IsOpen);
  Other := TLibrary.Create(LibraryFileName);
  try
    AssertEquals(Place, Other.Recent(1)[0].Position);
  finally
    Other.Free;
  end;
end;

{ The icon shows with ShowTrayIcon, with the boss key on, and while the window is in the tray;
  its hint is the book's title. }
procedure TMainFormTest.TrayIconFollowsTheSettings;
var
  S: TReaderSettings;
  G: TSpeechMainForm;
begin
  G := F as TSpeechMainForm;
  AssertFalse('none by default', F.TrayIconShown);
  AssertFalse(F.TrayIcon.Visible);
  AssertEquals('TyReader', F.TrayIcon.Hint);
  AssertTrue('the icon has its menu', F.TrayIcon.PopUpMenu = F.TrayMenu);
  S := F.Settings;
  S.ShowTrayIcon := True;
  F.ApplySettings(S);
  AssertTrue(F.TrayIconShown);
  AssertTrue(G.TrayIconOn);
  AssertTrue(F.OpenBookFile(FBook));
  AssertEquals('the book''s title', 'book', F.TrayIcon.Hint);
  F.CloseBook;
  AssertEquals('TyReader', F.TrayIcon.Hint);
  S.ShowTrayIcon := False;
  F.ApplySettings(S);
  AssertFalse(F.TrayIconShown);
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  AssertTrue('the boss key brings it, so the window can always be found', F.TrayIconShown);
  S.BossKeyEnabled := False;
  F.ApplySettings(S);
  AssertFalse(F.TrayIconShown);
  AssertFalse(G.TrayIconOn);
  // a click on it with the window shown brings the window to the front
  G.Events := '';
  F.TrayIcon.OnClick(F.TrayIcon);
  AssertEquals('show;', G.Events);
end;

procedure TMainFormTest.TrayMenuHasItsThreeCommands;
var
  G: TSpeechMainForm;
  S: TReaderSettings;
  Act: TCloseAction;
begin
  G := F as TSpeechMainForm;
  AssertEquals(4, F.TrayMenu.Items.Count);
  AssertEquals('显示窗口', F.TrayMenu.Items[0].Caption);
  AssertTrue('朗读', F.TrayMenu.Items[1].Action = F.actSpeak);
  AssertTrue(F.TrayMenu.Items[2].IsLine);
  AssertTrue('退出', F.TrayMenu.Items[3].Action = F.actExit);
  S := F.Settings;
  S.CloseToTray := True;
  F.ApplySettings(S);
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue(G.WindowGone);
  F.TrayMenu.Items[0].Click;
  AssertFalse('显示窗口 brings it back', G.WindowGone);
  AssertFalse(F.WindowHidden);
end;

{ The boss key hides the window and stops auto turning and the reading; pressed again, the window
  comes back as it was, without them. A press through the global key does the same. }
procedure TMainFormTest.BossKeyHidesAndRestores;
var
  G: TSpeechMainForm;
  Place: Integer;
begin
  UseFakeSpeech(True, []);
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);
  F.actAutoTurn.Execute;
  F.BossKeyPressed;
  AssertTrue(F.WindowHidden);
  AssertTrue(G.WindowGone);
  AssertFalse('auto turning stopped', F.View.AutoTurning);
  AssertTrue('the book stays open', F.View.HasDoc);
  Place := F.View.Position;
  F.BossKeyPressed;
  AssertFalse(F.WindowHidden);
  AssertFalse(G.WindowGone);
  AssertFalse('auto turning does not come back', F.View.AutoTurning);
  AssertEquals(Place, F.View.Position);
  F.actSpeak.Execute;
  AssertTrue(F.Speech.Active);
  G.FakeHotKey.Press;
  AssertTrue('the global key does it', F.WindowHidden);
  AssertFalse('the reading stopped', F.Speech.Active);
  AssertFalse(F.SpeechTimer.Enabled);
  G.FakeHotKey.Press;
  AssertFalse(F.WindowHidden);
  AssertFalse('the reading does not come back', F.Speech.Active);
end;

{ Registered while the boss key is on, once; a new key lets go of the old one first, and so
  does turning it off. }
procedure TMainFormTest.BossKeyIsRegisteredAsTheSettingsSay;
var
  S: TReaderSettings;
  Key: TFakeHotKey;
begin
  Key := (F as TSpeechMainForm).FakeHotKey;
  AssertEquals('off by default: nothing registered', '', Key.Log);
  S := F.Settings;
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  AssertEquals('register Ctrl+Q;', Key.Log);
  AssertFalse('no notice', F.NoticeBar.Visible);
  Key.Log := '';
  S.FontSize := 20;
  F.ApplySettings(S);
  AssertEquals('another setting: nothing again', '', Key.Log);
  S.BossKey := KeyCtrlAltB;
  F.ApplySettings(S);
  AssertEquals('unregister;register Ctrl+Alt+B;', Key.Log);
  Key.Log := '';
  S.BossKeyEnabled := False;
  F.ApplySettings(S);
  AssertEquals('unregister;', Key.Log);
  AssertEquals(0, Key.Held);
  // kept for the next run, and registered at the start
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  FreeAndNil(F);
  F := TSpeechMainForm.Create(nil);
  AssertEquals('register Ctrl+Alt+B;', (F as TSpeechMainForm).FakeHotKey.Log);
end;

{ A key another program holds: said, and no key is left held -- not the old one either. }
procedure TMainFormTest.TakenBossKeySaysSo;
var
  S: TReaderSettings;
  Key: TFakeHotKey;
begin
  Key := (F as TSpeechMainForm).FakeHotKey;
  S := F.Settings;
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  AssertEquals(scCtrl or (VK_A + 16), Key.Held);
  Key.Refuse := True;
  S.BossKey := KeyCtrlAltB;
  F.ApplySettings(S);
  AssertEquals('the old key let go of', 0, Key.Held);
  AssertTrue(F.NoticeBar.Visible);
  AssertEquals(Format(rsBossKeyTaken, ['Ctrl+Alt+B']), F.NoticeBar.Message);
  AssertEquals('老板键 Ctrl+Alt+B 已被别的程序占用，没有生效。', F.NoticeBar.Message);
  Key.Log := '';
  S.FontSize := 20;
  F.ApplySettings(S);
  AssertEquals('not tried again for another setting', '', Key.Log);
end;

{ With a modal window open (a dialog of this program) the boss key does nothing. }
procedure TMainFormTest.BossKeyWaitsForTheDialog;
var
  G: TSpeechMainForm;
begin
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.actAutoTurn.Execute;
  G.FakeModal := True;
  F.BossKeyPressed;
  AssertFalse(F.WindowHidden);
  AssertFalse(G.WindowGone);
  AssertTrue('auto turning goes on', F.View.AutoTurning);
  G.FakeModal := False;
  F.BossKeyPressed;
  AssertTrue(F.WindowHidden);
end;

{ Where there are no global keys: the settings dialog has no boss key row, and a stored boss key
  registers nothing and brings no tray icon. }
procedure TMainFormTest.NoGlobalKeysNoBossKey;
var
  S: TReaderSettings;
  Dlg: TSettingsForm;
begin
  S := F.Settings;
  S.BossKeyEnabled := True;
  F.ApplySettings(S);
  FreeAndNil(F);
  NextFakeHotKey := TFakeHotKey.Create(nil);
  NextFakeHotKey.NotSupported := True;
  F := TSpeechMainForm.Create(nil);
  AssertEquals('nothing registered', '', (F as TSpeechMainForm).FakeHotKey.Log);
  AssertFalse('no icon for a boss key that cannot be', F.TrayIconShown);
  Dlg := (F as TSpeechMainForm).SettingsDialog;
  try
    AssertFalse('the dialog has no boss key row', Dlg.BossKeyCheck.Visible);
    AssertFalse(Dlg.BossKeyEdit.Visible);
    AssertTrue('the tray rows stay', Dlg.ShowTrayCheck.Visible);
  finally
    Dlg.Free;
  end;
  F.BossKeyPressed;   // cannot come, but does no harm
end;


{ --- the page menu, about, the rest reminder (phase 4, Task 9) --- }

type
  TMenuViewAccess = class(TTyMenuView);
  TMenuPopupAccess = class(TTyMenuPopup);

{ AItem's rows that show. }
function ShownRows(AItem: TMenuItem): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to AItem.Count - 1 do
    if AItem.Items[I].Visible then
      Inc(Result);
end;

{ The old reader's page menu (design 6.5), every row bound to its action. }
procedure TMainFormTest.PageMenuIsLikeTheOldOne;

  procedure CheckRow(AItem: TMenuItem; AAction: TAction; const AName: string);
  begin
    AssertTrue(AName + ' is bound to its action', AItem.Action = AAction);
    AssertEquals(AName, AAction.Caption, AItem.Caption);
  end;

var
  M, Other, Marks, Conv: TMenuItem;
begin
  M := F.ViewMenu.Items;
  AssertEquals('the rows', 14, M.Count);
  CheckRow(M[0], F.actOpen, '打开…');
  AssertEquals('打开…', M[0].Caption);
  AssertTrue(M[1] = F.MenuRecentBooks);
  AssertEquals('最近阅读', M[1].Caption);
  Marks := M[2];
  AssertTrue(Marks = F.MenuBookmarks);
  AssertEquals('书签', Marks.Caption);
  CheckRow(M[3], F.actSpeak, '朗读');
  AssertTrue('a toggle', M[3].ShowAlwaysCheckable);
  AssertTrue(M[4] = F.MenuSpeakHere);
  AssertEquals('从这里朗读', M[4].Caption);
  Conv := M[5];
  AssertTrue(Conv = F.ConvertMenu);
  AssertEquals('简繁', Conv.Caption);
  CheckRow(M[6], F.actFind, '查找…');
  AssertEquals('查找…', M[6].Caption);
  AssertTrue(M[7] = F.MenuFindSelection);
  AssertEquals('查找所选文字', M[7].Caption);
  CheckRow(M[8], F.actCopy, '复制');
  CheckRow(M[9], F.actSelectAll, '全选');
  Other := M[10];
  AssertTrue(Other = F.OtherMenu);
  AssertEquals('其他功能', Other.Caption);
  AssertTrue(M[11].IsLine);
  CheckRow(M[12], F.actSettings, '设置…');
  CheckRow(M[13], F.actExit, '退出');
  // 最近阅读: filled when the menu pops up; the placeholder until then
  AssertEquals(1, F.MenuRecentBooks.Count);
  AssertTrue(F.MenuRecentBooks[0] = F.MenuRecentNone);
  // 书签: add, a line, then the book's bookmarks
  AssertEquals(2, Marks.Count);
  CheckRow(Marks[0], F.actAddBookmark, '加书签');
  AssertTrue(Marks[1].IsLine);
  // 简繁: one of three
  AssertEquals(3, Conv.Count);
  CheckRow(Conv[0], F.actConvertNone, '不转换');
  CheckRow(Conv[1], F.actConvertSimplified, '转为简体');
  CheckRow(Conv[2], F.actConvertTraditional, '转为繁体');
  AssertTrue(Conv[0].RadioItem and Conv[1].RadioItem and Conv[2].RadioItem);
  // 其他功能
  AssertEquals(9, Other.Count);
  CheckRow(Other[0], F.actFullScreen, '全屏');
  CheckRow(Other[1], F.actAutoTurn, '自动翻页');
  CheckRow(Other[2], F.actJump, '跳转…');
  CheckRow(Other[3], F.actTocRules, '目录规则…');
  AssertTrue(Other[4] = F.EncodingMenu);
  AssertEquals('编码', Other[4].Caption);
  AssertEquals(6, Other[4].Count);
  CheckRow(Other[5], F.actSaveAs, '另存为…');
  CheckRow(Other[6], F.actCloseBook, '关闭本书');
  CheckRow(Other[7], F.actToggleSidebar, '侧栏');
  AssertTrue('a toggle', Other[7].ShowAlwaysCheckable);
  CheckRow(Other[8], F.actAbout, '关于…');
  AssertEquals('关于…', Other[8].Caption);
  // the speech row goes with its command
  F.actSpeak.Visible := False;
  AssertFalse('no engine, no row', M[3].Visible);
  F.actSpeak.Visible := True;
  AssertTrue(M[3].Visible);
end;

{ 最近阅读: the library's ten latest books, read again each time the menu pops up; a row opens its
  book. With none, one row that does nothing. }
procedure TMainFormTest.RecentSubmenuFollowsTheLibrary;
var
  I: Integer;
  Name, Books: string;
begin
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertEquals('nothing read yet: the placeholder alone', 1, F.MenuRecentBooks.Count);
  AssertTrue(F.MenuRecentNone.Visible);
  AssertFalse('it does nothing', F.MenuRecentNone.Enabled);
  AssertEquals('（无）', F.MenuRecentNone.Caption);
  // twelve books read a minute apart (the library keeps whole seconds)
  Books := '';
  for I := 1 to 12 do
  begin
    Name := FDir + Format('b%.2d.txt', [I]);
    WriteFile(Name, BookText(20 + I));   // a text of its own: the library knows a book by it
    if Books <> '' then
      Books := Books + ',';
    Books := Books + Format('{"fingerprint": "%s", "path": "%s", "title": "b%.2d", ' +
      '"lastRead": "2026-12-01T10:%.2d:00"}', [TLibrary.FingerprintOf(Name),
      StringReplace(Name, '\', '\\', [rfReplaceAll]), I, I]);
  end;
  FreeAndNil(F);
  WriteFile(FDir + 'library.json', Format('{"version": %d, "books": [%s]}',
    [LibraryFormat, Books]));
  F := TSpeechMainForm.Create(nil);
  AssertEquals('not before the menu pops up', 1, F.MenuRecentBooks.Count);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertFalse(F.MenuRecentNone.Visible);
  AssertEquals('the ten latest', 10, ShownRows(F.MenuRecentBooks));
  AssertEquals('and the placeholder, hidden', 11, F.MenuRecentBooks.Count);
  for I := 0 to 9 do
  begin
    AssertEquals('latest first', Format('b%.2d', [12 - I]), F.MenuRecentBooks[I].Caption);
    AssertTrue(F.MenuRecentBooks[I].Enabled);
  end;
  F.MenuRecentBooks[4].Click;   // b08
  AssertEquals('the row opens its book', FDir + 'b08.txt', F.Session.Book.Path);
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertEquals('read again: it is the latest now', 'b08', F.MenuRecentBooks[0].Caption);
  AssertEquals('b12', F.MenuRecentBooks[1].Caption);
  AssertEquals('still ten', 10, ShownRows(F.MenuRecentBooks));
  AssertEquals('b03', F.MenuRecentBooks[9].Caption);
  // the open book's row leaves it as it is
  F.View.GotoPos(500);
  I := F.View.Position;
  F.MenuRecentBooks[0].Click;
  AssertEquals(FDir + 'b08.txt', F.Session.Book.Path);
  AssertEquals('not opened again', I, F.View.Position);
end;

{ 书签: add, then the open book's bookmarks (twenty at most), each row as the sidebar's; a row
  goes there. Nothing to mark without a book. }
procedure TMainFormTest.BookmarkSubmenuGoesThere;
var
  I: Integer;
  Places: array[1..22] of Integer;
begin
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertFalse('no book, no bookmarks', F.MenuBookmarks.Enabled);
  AssertTrue(F.OpenBookFile(FBook));
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertTrue(F.MenuBookmarks.Enabled);
  AssertEquals('none yet: add and the line', 2, F.MenuBookmarks.Count);
  for I := 1 to 22 do
  begin
    F.View.GotoPos(I * 800);
    Places[I] := F.View.Position;
    AssertTrue(F.AddBookmarkHere);
  end;
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertEquals('twenty at most', 22, F.MenuBookmarks.Count);
  AssertTrue(F.MenuBookmarks[0].Action = F.actAddBookmark);
  AssertTrue(F.MenuBookmarks[1].IsLine);
  for I := 0 to 19 do
    AssertEquals('as the sidebar shows it', F.BookmarkList.Items[I], F.MenuBookmarks[I + 2].Caption);
  F.View.GotoPos(0);
  F.MenuBookmarks[2 + 4].Click;
  AssertEquals('the row goes there', Places[5], F.View.Position);
  F.CloseBook;
  F.ViewMenu.OnPopup(F.ViewMenu);
  AssertEquals('the book''s rows go with it', 2, F.MenuBookmarks.Count);
  AssertFalse(F.MenuBookmarks.Enabled);
end;

{ A reading command's row shows its first key in effect, as a global command's does; the key does
  not act through the menu (no control has the menu as its own, so LCL never asks it for keys):
  it acts on the page only, as before. }
procedure TMainFormTest.ReadingCommandItemShowsItsKey;
begin
  AssertEquals('Ctrl+C on the row', ShortCut(VK_C, [ssCtrl]), F.MenuCopy.ShortCut);
  AssertEquals('not on the action', 0, F.actCopy.ShortCut);
  AssertEquals('a global command''s row as before', ShortCut(VK_O, [ssCtrl]), F.MenuOpen.ShortCut);
  SetShortcuts(cmCopy, [scCtrl or scShift or VK_C, scCtrl or VK_C]);
  AssertEquals('the first key', ShortCut(VK_C, [ssCtrl, ssShift]), F.MenuCopy.ShortCut);
  AssertEquals(0, F.actCopy.ShortCut);
  SetShortcuts(cmCopy, []);
  AssertEquals('none', 0, F.MenuCopy.ShortCut);
  AssertTrue('the page has no menu of its own', F.View.PopupMenu = nil);
  AssertTrue(F.ReadHost.PopupMenu = nil);
  AssertTrue('it pops the menu up itself', Assigned(F.View.OnContextPopup));
  AssertTrue(Assigned(F.ReadHost.OnContextPopup));
end;

procedure TMainFormTest.AboutShowsTheVersion;
var
  G: TSpeechMainForm;
begin
  G := F as TSpeechMainForm;
  AssertEquals('4.0.0', AppVersion);
  AssertEquals('关于…', F.actAbout.Caption);
  AssertEquals('no key', 0, F.actAbout.ShortCut);
  AssertTrue('the page menu has it', F.MenuAbout.Action = F.actAbout);
  F.actAbout.Execute;
  AssertEquals('shown once', 1, G.AboutShown);
  AssertEquals('TyReader', G.AboutAppName);
  AssertEquals(AppVersion, G.AboutVersion);
  AssertEquals(rsAboutDescription, G.AboutDescription);
  AssertEquals('本地小说阅读器，AwayReader 的新版。', rsAboutDescription);
  AssertEquals('Apache-2.0', G.AboutLicense);
  AssertEquals('版权所有 (C) 2008-2026 Awaysoft.com', G.AboutCopyright);
  AssertEquals('no homepage', '', G.AboutHomepage);
  // the runner has no LICENSE beside it, nor in its resources
  AssertEquals('the name alone', 'Apache-2.0', G.AboutLicenseText);
end;

{ The license's text from the program's resources or its folder; 'Apache-2.0' when neither has
  it. }
procedure TMainFormTest.LicenseTextComesFromTheFile;
var
  Repo: string;
begin
  AssertEquals('no file', 'Apache-2.0', LicenseText(FDir + 'no-such-file'));
  Repo := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'LICENSE');
  AssertTrue('the repository''s', FileExists(Repo));
  AssertTrue('the whole text', Pos('Apache License', LicenseText(Repo)) > 0);
  AssertTrue(Pos('END OF TERMS AND CONDITIONS', LicenseText(Repo)) > 0);
end;

{ With the reminder on, every RestHours hours of time counted as reading a notice says to rest,
  once, and the count starts again; so it does after ten minutes with no time counted. }
procedure TMainFormTest.RestReminderAfterTheHours;
var
  S: TReaderSettings;
  T: TDateTime;

  procedure ReadFor(ASeconds: Integer);
  var
    J: Integer;
  begin
    for J := 1 to ASeconds do
    begin
      T := T + 1 / SecsPerDay;
      F.LastActivity := T;
      F.AccrueReading(True, T);
    end;
  end;

begin
  AssertTrue(F.OpenBookFile(FBook));
  T := Now;
  ReadFor(10);
  AssertEquals('off by default: not counted', 0, F.RestSeconds);
  S := F.Settings;
  S.RestReminder := True;
  S.RestHours := 1;
  F.ApplySettings(S);
  ReadFor(3599);
  AssertFalse('not yet', F.NoticeBar.Visible);
  AssertEquals(3599, F.RestSeconds);
  ReadFor(1);
  AssertTrue('an hour of reading', F.NoticeBar.Visible);
  AssertEquals(Format(rsRestReminder, [1]), F.NoticeBar.Message);
  AssertEquals('已经读了 1 小时，休息一下眼睛吧。', F.NoticeBar.Message);
  AssertEquals('the count starts again', 0, F.RestSeconds);
  F.NoticeBar.Visible := False;
  ReadFor(1800);
  AssertEquals(1800, F.RestSeconds);
  // away: no time counted
  F.AccrueReading(True, T + 599 / SecsPerDay);
  AssertEquals('under ten minutes away', 1800, F.RestSeconds);
  F.AccrueReading(True, T + 600 / SecsPerDay);
  AssertEquals('ten minutes away start it again', 0, F.RestSeconds);
  T := T + 600 / SecsPerDay;
  ReadFor(3599);
  AssertFalse('the half hour before is forgotten', F.NoticeBar.Visible);
  // two hours: said as two
  S.RestHours := 2;
  F.ApplySettings(S);
  ReadFor(3601);
  AssertTrue(F.NoticeBar.Visible);
  AssertEquals(Format(rsRestReminder, [2]), F.NoticeBar.Message);
  // turned off: the count goes
  ReadFor(5);
  S.RestReminder := False;
  F.ApplySettings(S);
  AssertEquals(0, F.RestSeconds);
end;

{ The page menu and its 其他功能 submenu as the themed popup draws them, off-screen. }
procedure TMainFormTest.WritesMenuSamples;

  procedure SaveView(APopup: TTyMenuPopup; const AName: string);
  var
    View: TTyMenuView;
    Bmp: TBitmap;
    Png: TPortableNetworkGraphic;
    W, H: Integer;
  begin
    View := APopup.ViewForTest;
    W := TMenuViewAccess(View).MeasureWidth(96);
    H := TMenuViewAccess(View).MeasureHeight(96);
    Bmp := TBitmap.Create;
    Png := TPortableNetworkGraphic.Create;
    try
      Bmp.PixelFormat := pf24bit;
      Bmp.SetSize(W, H);
      Bmp.Canvas.Brush.Color := clWhite;
      Bmp.Canvas.FillRect(0, 0, W, H);
      TMenuViewAccess(View).RenderTo(Bmp.Canvas, Rect(0, 0, W, H), 96);
      Png.Assign(Bmp);
      Png.SaveToFile(LookSampleDir + AName);
    finally
      Png.Free;
      Bmp.Free;
    end;
  end;

  { The row of AItem among ViewMenu's rows that show. }
  function RowOf(AItem: TMenuItem): Integer;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 0 to AItem.MenuIndex - 1 do
      if AItem.Parent.Items[I].Visible then
        Inc(Result);
  end;

var
  Popup: TTyMenuPopup;
begin
  UseFakeSpeech(True, []);
  WriteFile(FDir + 'other.txt', BookText(50));
  AssertTrue(F.OpenBookFile(FDir + 'other.txt'));
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(3000);
  AssertTrue(F.AddBookmarkHere);
  F.ViewMenu.OnPopup(F.ViewMenu);
  Popup := F.ViewMenu.RendererForTest;
  SaveView(Popup, 'menu-page-light.png');
  Popup.ActivateRowForTest(RowOf(F.OtherMenu));
  AssertNotNull('the submenu opened', TMenuPopupAccess(Popup).ChildForTest);
  SaveView(TMenuPopupAccess(Popup).ChildForTest, 'menu-other-light.png');
  Popup.ActivateRowForTest(RowOf(F.MenuRecentBooks));
  SaveView(TMenuPopupAccess(Popup).ChildForTest, 'menu-recent-light.png');
  Popup.ActivateRowForTest(RowOf(F.MenuBookmarks));
  SaveView(TMenuPopupAccess(Popup).ChildForTest, 'menu-bookmarks-light.png');
  AssertTrue(FileExists(LookSampleDir + 'menu-other-light.png'));
end;

{ The About dialog with what actAbout gives it, laid out and drawn off-screen. }
procedure TMainFormTest.WritesAboutSample;
var
  Info: TTyAboutInfo;
  Dlg: TTyAboutForm;
begin
  F.actAbout.Execute;   // fills AboutDialog; the seam shows nothing
  Info := Default(TTyAboutInfo);
  Info.AppName := F.AboutDialog.AppName;
  Info.Version := F.AboutDialog.Version;
  Info.Description := F.AboutDialog.Description;
  Info.Copyright := F.AboutDialog.Copyright;
  Info.License := F.AboutDialog.License;
  Info.LicenseText := LicenseText(ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim +
    'LICENSE'));
  Info.AppIcon := F.AboutDialog.AppIcon.Graphic;
  Dlg := TyBuildAboutDialog('', Info);
  try
    SaveWindowSample(Dlg, 'about-light.png');
  finally
    Dlg.Free;
  end;
  AssertTrue(FileExists(LookSampleDir + 'about-light.png'));
end;

{ --- phase 3's leftovers (phase 4, Task 10) --- }

{ Minor 7: a read-only target is not written over (the replace would clear the attribute and
  leave a read-only backup): a notice says so. }
procedure TMainFormTest.SaveAsOverAReadOnlyFileIsRefused;
var
  Target: string;
begin
  AssertTrue(F.OpenBookFile(FBook));
  Target := FDir + 'locked.txt';
  WriteFile(Target, 'old');
  if FileSetAttr(Target, faReadOnly) <> 0 then
    Ignore('this platform cannot mark a file read-only');
  try
    AssertFalse('not saved', F.SaveBookAs(Target));
    AssertTrue('a notice', F.NoticeBar.Visible);
    AssertEquals(Format(rsSaveReadOnly, ['locked.txt']), F.NoticeBar.Message);
    AssertEquals('“locked.txt”是只读文件，没有保存。', F.NoticeBar.Message);
    AssertEquals('the file is as it was', 'old', ReadFileToString(Target));
    AssertTrue('and read-only still', FileGetAttr(Target) and faReadOnly <> 0);
  finally
    FileSetAttr(Target, 0);
  end;
  AssertTrue('writable: saved', F.SaveBookAs(Target));
  AssertTrue('written over', ReadFileToString(Target) <> 'old');
end;

{ Minor 8: auto turning waits while a modal window of the page is open -- the
  jump and rename questions, the TOC rules, a confirmation, the file dialogs, About -- and goes on
  once it closes; the settings dialog lets it run, for its live preview. }
procedure TMainFormTest.DialogsPauseAutoTurn;
var
  G: TSpeechMainForm;
  Dlg: TSettingsForm;
begin
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(1000);
  AssertTrue(F.AddBookmarkHere);
  F.actAutoTurn.Execute;
  AssertFalse('it turns', G.AutoTurnWaits);
  F.actJump.Execute;
  F.BookmarkList.ItemIndex := 0;
  F.MenuBookmarkRename.Click;
  F.actTocRules.Execute;
  F.actOpen.Execute;
  F.actSaveAs.Execute;
  F.actAbout.Execute;
  AssertEquals('ask paused;ask paused;TTocRulesForm paused;open paused;' +
    'save paused;about paused;', G.DialogLog);
  AssertTrue('still on', F.View.AutoTurning);
  AssertFalse('and turning again', G.AutoTurnWaits);
  G.DialogLog := '';
  F.actSettings.Execute;
  AssertEquals('the settings dialog: it runs', 'TSettingsForm running;', G.DialogLog);
  // a confirmation, here the one the shortcuts page asks before it moves a key
  Dlg := G.SettingsDialog;
  try
    F.OnConfirm := @ConfirmWhileTurning;
    Dlg.ShortcutList.ItemIndex := Ord(cmFind);
    Dlg.HotKeyEdit.HotKey := scCtrl or (VK_A + 1);   // Ctrl+B, the bookmark command's
    FConfirmWaited := False;
    Dlg.AddKeyButton.Click;
    AssertTrue('the question pauses it', FConfirmWaited);
    AssertFalse('the settings dialog alone does not', G.AutoTurnWaits);
  finally
    Dlg.Free;
  end;
end;

{ Minor 8: pressing or dragging on the progress track, or dragging the scroll bar's thumb, pauses
  auto turning until it is let go of; a release that went elsewhere ends it at the next tick of
  the clock. }
procedure TMainFormTest.DragsPauseAutoTurn;
var
  G: TSpeechMainForm;
  P: Integer;
begin
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.actAutoTurn.Execute;
  F.ProgressTrack.OnMouseDown(F.ProgressTrack, mbLeft, [ssLeft], 10, 5);
  AssertTrue('pressed on the track', G.AutoTurnWaits);
  F.ProgressTrack.OnMouseUp(F.ProgressTrack, mbLeft, [], 10, 5);
  AssertFalse('let go of', G.AutoTurnWaits);
  F.ProgressTrack.OnMouseDown(F.ProgressTrack, mbRight, [ssRight], 10, 5);
  AssertFalse('the right button drags nothing', G.AutoTurnWaits);
  P := F.ReadScroll.Position;
  F.ReadScroll.OnScroll(F.ReadScroll, scTrack, P);
  AssertTrue('the thumb dragged', G.AutoTurnWaits);
  F.ReadScroll.OnScroll(F.ReadScroll, scEndScroll, P);
  AssertFalse('let go of', G.AutoTurnWaits);
  F.ProgressTrack.OnMouseDown(F.ProgressTrack, mbLeft, [ssLeft], 10, 5);
  F.ClockTimer.OnTimer(F.ClockTimer);
  AssertFalse('nothing held any more at the clock''s tick', G.AutoTurnWaits);
  AssertTrue(F.View.AutoTurning);
end;

{ Minor 9: in full screen the bars neither come nor go while a modal window is open. }
procedure TMainFormTest.EdgesWaitForADialog;
var
  G: TSpeechMainForm;
  T: TDateTime;
begin
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.SetFullScreen(True);
  LayOut(F);
  T := Now;
  G.FakeModal := True;
  F.EdgeTick(Point(300, 0), T);
  AssertFalse('the top edge brings nothing under a dialog', F.WindowBar.Visible);
  G.FakeModal := False;
  F.EdgeTick(Point(300, 0), T);
  AssertTrue(F.WindowBar.Visible);
  G.FakeModal := True;
  F.EdgeTick(Point(300, 300), After(T, 2));
  AssertTrue('nor takes a bar away', F.WindowBar.Visible);
  G.FakeModal := False;
  F.EdgeTick(Point(300, 300), After(T, 2));
  AssertFalse('the dialog closed: it goes', F.WindowBar.Visible);
end;

{ The sidebar's key in full screen takes the sidebar away even with the pointer at the left edge;
  the edge brings it back only once the pointer has left it. }
procedure TMainFormTest.SidebarKeyAtTheLeftEdgeWaitsForThePointer;
var
  T: TDateTime;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.SetFullScreen(True);
  LayOut(F);
  T := Now;
  F.EdgeTick(Point(1, 300), T);
  AssertTrue('the left edge brings it', F.SidePanel.Visible);
  F.actToggleSidebar.Execute;
  AssertFalse('the key takes it away', F.SidePanel.Visible);
  F.EdgeTick(Point(1, 300), After(T, 0.1));
  F.EdgeTick(Point(1, 310), After(T, 0.2));
  AssertFalse('the pointer still at the edge: it stays away', F.SidePanel.Visible);
  F.EdgeTick(Point(200, 310), After(T, 0.3));
  F.EdgeTick(Point(1, 310), After(T, 0.4));
  AssertTrue('the pointer left and came back: it comes', F.SidePanel.Visible);
  // the key brings it back at once, wherever the pointer is
  F.actToggleSidebar.Execute;
  AssertFalse(F.SidePanel.Visible);
  F.actToggleSidebar.Execute;
  AssertTrue(F.SidePanel.Visible);
end;

{ --- follow-ups to Tasks 7 and 8 --- }

{ The speech engine (SAPI takes 60-170 ms to make) is made after the window first shows, from a
  queued call; the command shows until the engine says it has no voice. A key that needs it
  before then makes it at once. }
procedure TMainFormTest.SpeechEngineWaitsForTheWindow;
var
  G: TSpeechMainForm;
begin
  UseFakeSpeech(False, []);
  G := F as TSpeechMainForm;
  AssertEquals('none made with the window', 0, G.EnginesMade);
  AssertNull('nothing to read with yet', F.Speech);
  AssertTrue('the command shows until the engine says otherwise', F.actSpeak.Visible);
  AssertTrue(F.SpeakButton.Visible);
  AssertTrue(F.MenuSpeak.Visible);
  F.OnShow(F);
  AssertEquals('queued at the first show, not made in it', 0, G.EnginesMade);
  Application.ProcessMessages;   // the queued call
  AssertEquals('made once the window is up', 1, G.EnginesMade);
  AssertNotNull(F.Speech);
  AssertFalse('no engine here: the command goes', F.actSpeak.Visible);
  AssertFalse(F.SpeakButton.Visible);
  AssertFalse(F.MenuSpeak.Visible);
  AssertFalse(F.MenuTraySpeak.Visible);
  F.OnShow(F);   // shown again, back from the tray
  Application.ProcessMessages;
  F.EnsureSpeechEngine;
  AssertEquals('one engine for the window', 1, G.EnginesMade);
  // the key before the window shows
  UseFakeSpeech(True, ['Voice A']);
  G := F as TSpeechMainForm;
  AssertTrue(F.OpenBookFile(FBook));
  F.actSpeak.Execute;
  AssertEquals('made for the key', 1, G.EnginesMade);
  AssertTrue('and reading', F.Speech.Active);
  AssertEquals(1, Length(FFake.Spoken));
  // so does the settings dialog, for its voices
  UseFakeSpeech(True, ['Voice A']);
  G := F as TSpeechMainForm;
  G.SettingsDialog.Free;
  AssertEquals('made for the dialog', 1, G.EnginesMade);
  // a window freed before its queued call runs leaves nothing to run
  F.OnShow(F);
  FreeAndNil(F);
  Application.ProcessMessages;
end;

{ Listening is reading: while the book is read aloud its time counts in the background, minimized
  and in the tray too. }
procedure TMainFormTest.ListeningCountsAsReadingAnywhere;
var
  S: TReaderSettings;
  Act: TCloseAction;
  T: TDateTime;
  Before: Integer;
begin
  UseFakeSpeech(True, []);
  AssertTrue(F.OpenBookFile(FBook));
  T := Now;
  F.LastActivity := T - 600 / SecsPerDay;   // no key for ten minutes
  Before := F.Session.ReadSeconds;
  F.AccrueReading(False, T);
  AssertEquals('in the background, nothing read aloud', Before, F.Session.ReadSeconds);
  F.actSpeak.Execute;
  F.AccrueReading(False, T);
  AssertEquals('in the background, read aloud', Before + 1, F.Session.ReadSeconds);
  F.WindowState := wsMinimized;
  F.AccrueReading(True, T);
  AssertEquals('minimized', Before + 2, F.Session.ReadSeconds);
  F.WindowState := wsNormal;
  S := F.Settings;
  S.CloseToTray := True;
  F.ApplySettings(S);
  Act := caFree;
  F.OnClose(F, Act);
  AssertTrue(F.WindowHidden);
  F.AccrueReading(False, T);
  AssertEquals('in the tray', Before + 3, F.Session.ReadSeconds);
  F.actSpeak.Execute;
  AssertFalse(F.Speech.Active);
  F.AccrueReading(False, T);
  AssertEquals('stopped: the tray counts nothing', Before + 3, F.Session.ReadSeconds);
end;

{ When the system shuts down the library's lock is waited for 2 s, not 10: the system gives the
  program little time. }
procedure TMainFormTest.EndOfSessionWaitsLess;
var
  Lock: TFileLock;
  Start, Took: QWord;
begin
  AssertTrue(F.OpenBookFile(FBook));
  F.View.GotoPos(7000);   // a place to save
  AssertEquals('a close waits ten seconds', 10000, F.CloseWaitMs);
  AssertTrue('another copy has the lock',
    TFileLock.Acquire(FDir + 'library.json', 100, Lock));
  try
    Start := GetTickCount64;
    F.SessionEnding(Application);
    Took := GetTickCount64 - Start;
  finally
    Lock.Free;
  end;
  AssertEquals(2000, F.CloseWaitMs);
  AssertTrue('two seconds (' + IntToStr(Took) + ' ms)', (Took >= 1900) and (Took < 5000));
  AssertFalse('closed as at a real exit', F.Session.IsOpen);
end;

{ The boss key is global: one a command's key in effect already has would take that key from the
  command. A settings file edited by hand that asks for it gets no boss key and a notice; it is
  registered once the command lets the key go. }
procedure TMainFormTest.BossKeyUsedByACommandIsNotRegistered;
const
  KeyCtrlF = scCtrl or (VK_A + 5);
  KeyCtrlK = scCtrl or (VK_A + 10);
var
  S: TReaderSettings;
  Key: TFakeHotKey;
begin
  FreeAndNil(F);   // it writes its settings as it goes
  S := DefaultSettings;
  S.BossKeyEnabled := True;
  S.BossKey := KeyCtrlF;   // find's
  SaveSettings(SettingsFileName, S);
  F := TSpeechMainForm.Create(nil);
  Key := (F as TSpeechMainForm).FakeHotKey;
  AssertEquals('nothing registered', '', Key.Log);
  AssertEquals(0, Key.Held);
  AssertTrue('a notice', F.NoticeBar.Visible);
  AssertEquals(Format(rsBossKeyUsedByCommand, ['Ctrl+F', rsCmdFind]), F.NoticeBar.Message);
  AssertEquals('Ctrl+F 已经用于“查找”，不能当老板键。', F.NoticeBar.Message);
  F.NoticeBar.Visible := False;
  S := F.Settings;
  S.FontSize := 20;
  F.ApplySettings(S);
  AssertFalse('said once', F.NoticeBar.Visible);
  // find takes another key: the boss key is free now
  S.Shortcuts[cmFind] := nil;
  SetLength(S.Shortcuts[cmFind], 1);
  S.Shortcuts[cmFind][0] := KeyCtrlK;
  F.ApplySettings(S);
  AssertEquals('register Ctrl+F;', Key.Log);
  // and taken back: let go of
  Key.Log := '';
  S.Shortcuts[cmFind] := nil;   // a new list: the form's is shared with S
  SetLength(S.Shortcuts[cmFind], 1);
  S.Shortcuts[cmFind][0] := KeyCtrlF;
  F.ApplySettings(S);
  AssertEquals('unregister;', Key.Log);
  AssertTrue(F.NoticeBar.Visible);
end;

initialization
  RegisterTest(TMainFormTest);

end.
