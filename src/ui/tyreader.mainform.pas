unit tyreader.mainform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, LCLType, Forms, Controls, StdCtrls, Menus, ActnList, ExtCtrls,
  Dialogs,
  tyControls.Form, tyControls.GlyphButtons, tyControls.Icons.Lucide, tyControls.Panel,
  tyControls.TyLabel, tyControls.TrackBar, tyControls.ScrollBar, tyControls.ListBox,
  tyControls.Menu, tyControls.Dialogs.FileDialog, tyControls.Hint, tyControls.Alert,
  tyControls.TabSet, tyControls.Splitter, tyControls.Dialogs, tyControls.SearchBox,
  tyControls.Dialogs.About,
  tyreader.jsonfile, tyreader.settings, tyreader.bookshelf, tyreader.session, tyreader.view,
  tyreader.selection, tyreader.search, tyreader.settingsform, tyreader.tocrulesform,
  tyreader.speech, tyreader.hanconv, tyreader.platform.hotkey,
  tyreader.commands;   // after Menus: ShortcutToText is the fixed English form

const
  MaxListedHits = 1000;   // rows of the search results list; the rest are reached with "next"

type
  // TConfirmEvent is the settings dialog's (tyreader.settingsform), which asks too
  TQueryEvent = function: Boolean of object;
  TCopyTextEvent = procedure(const AText: string) of object;
  { The bars that come over the page in full screen when the pointer reaches an edge. }
  TEdgeOverlay = (eoTop, eoBottom, eoLeft);

  TMainForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    FullScreenButton: TTyGlyphButton;
    SettingsButton: TTyGlyphButton;
    ModeButton: TTyGlyphButton;
    SidebarButton: TTyGlyphButton;
    FindButton: TTyGlyphButton;
    BookmarkButton: TTyGlyphButton;
    AutoTurnButton: TTyGlyphButton;
    SpeakButton: TTyGlyphButton;
    OpenButton: TTyGlyphButton;
    NoticeBar: TTyAlert;
    BottomBar: TTyPanel;
    BottomRule: TTyPanel;
    StatusLabel: TTyLabel;
    ClockLabel: TTyLabel;
    ReadTimeLabel: TTyLabel;
    PercentLabel: TTyLabel;
    ProgressTrack: TTyTrackBar;
    SidePanel: TTyPanel;
    SideTabs: TTyTabSet;
    TocList: TTyListBox;
    BookmarkList: TTyListBox;
    SearchList: TTyListBox;
    SideSplitter: TTySplitter;
    ReadScroll: TTyScrollBar;
    ReadColumn: TTyPanel;
    FindBar: TTyPanel;
    FindBox: TTySearchBox;
    RegexButton: TTySpeedButton;
    FindPrevButton: TTyGlyphButton;
    FindNextButton: TTyGlyphButton;
    FindCountLabel: TTyLabel;
    FindCloseButton: TTyGlyphButton;
    ReadHost: TTyPanel;
    RecentTitle: TTyLabel;
    RecentList: TTyListBox;
    LucideIcons: TTyLucideIconFont;
    ThemedHints: TTyHint;
    Actions: TActionList;
    actOpen: TAction;
    actCloseBook: TAction;
    actToggleSidebar: TAction;
    actToggleMode: TAction;
    actSettings: TAction;
    actAddBookmark: TAction;
    actJump: TAction;
    actFind: TAction;
    actTocRules: TAction;
    actFindNext: TAction;
    actFindPrev: TAction;
    actExit: TAction;
    actFullScreen: TAction;
    actAutoTurn: TAction;
    actSaveAs: TAction;
    actSpeak: TAction;
    actConvertNone: TAction;
    actConvertSimplified: TAction;
    actConvertTraditional: TAction;
    actAbout: TAction;
    actCopy: TAction;
    actSelectAll: TAction;
    actNextLine: TAction;
    actPrevLine: TAction;
    actNextPage: TAction;
    actPrevPage: TAction;
    actNextParagraph: TAction;
    actGotoStart: TAction;
    actGotoEnd: TAction;
    ViewMenu: TTyPopupMenu;
    MenuOpen: TMenuItem;
    MenuRecentBooks: TMenuItem;
    MenuRecentNone: TMenuItem;
    MenuBookmarks: TMenuItem;
    MenuAddBookmark: TMenuItem;
    MenuBookmarkLine: TMenuItem;
    MenuSpeak: TMenuItem;
    MenuSpeakHere: TMenuItem;
    ConvertMenu: TMenuItem;
    MenuConvertNone: TMenuItem;
    MenuConvertSimplified: TMenuItem;
    MenuConvertTraditional: TMenuItem;
    MenuFind: TMenuItem;
    MenuFindSelection: TMenuItem;
    MenuCopy: TMenuItem;
    MenuSelectAll: TMenuItem;
    OtherMenu: TMenuItem;
    MenuFullScreen: TMenuItem;
    MenuAutoTurn: TMenuItem;
    MenuJump: TMenuItem;
    MenuTocRules: TMenuItem;
    EncodingMenu: TMenuItem;
    EncAuto: TMenuItem;
    EncUTF8: TMenuItem;
    EncGBK: TMenuItem;
    EncBig5: TMenuItem;
    EncUTF16LE: TMenuItem;
    EncUTF16BE: TMenuItem;
    MenuSaveAs: TMenuItem;
    MenuCloseBook: TMenuItem;
    MenuToggleSidebar: TMenuItem;
    MenuAbout: TMenuItem;
    MenuSeparator: TMenuItem;
    MenuSettings: TMenuItem;
    MenuExit: TMenuItem;
    BookmarkMenu: TTyPopupMenu;
    MenuBookmarkGo: TMenuItem;
    MenuBookmarkRename: TMenuItem;
    MenuBookmarkDelete: TMenuItem;
    RecentMenu: TTyPopupMenu;
    MenuRecentOpen: TMenuItem;
    MenuRecentRemove: TMenuItem;
    TocMenu: TTyPopupMenu;
    MenuTocRulesHere: TMenuItem;
    OpenDlg: TTyOpenDialog;
    SaveDlg: TTySaveDialog;
    SaveTimer: TTimer;
    ClockTimer: TTimer;
    StatusTimer: TTimer;
    EdgeTimer: TTimer;
    SpeechTimer: TTimer;
    TrayMenu: TTyPopupMenu;
    MenuTrayShow: TMenuItem;
    MenuTraySpeak: TMenuItem;
    MenuTraySeparator: TMenuItem;
    MenuTrayExit: TMenuItem;
    AboutDialog: TTyAboutDialog;
    TrayIcon: TTrayIcon;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormActivate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormDropFiles(Sender: TObject; const FileNames: array of string);
    procedure actOpenExecute(Sender: TObject);
    procedure actCloseBookExecute(Sender: TObject);
    procedure actToggleModeExecute(Sender: TObject);
    procedure actSettingsExecute(Sender: TObject);
    procedure actTocRulesExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
    procedure ViewMenuPopup(Sender: TObject);
    procedure EncodingClick(Sender: TObject);
    procedure ProgressTrackChange(Sender: TObject);
    procedure ProgressTrackMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ProgressTrackMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ReadScrollChange(Sender: TObject);
    procedure ReadScrollScroll(Sender: TObject; ScrollCode: TScrollCode;
      var ScrollPos: Integer);
    procedure RecentListDblClick(Sender: TObject);
    procedure RecentListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure RecentListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure MenuRecentOpenClick(Sender: TObject);
    procedure MenuRecentRemoveClick(Sender: TObject);
    procedure SaveTimerTimer(Sender: TObject);
    procedure ClockTimerTimer(Sender: TObject);
    procedure StatusTimerTimer(Sender: TObject);
    procedure actToggleSidebarExecute(Sender: TObject);
    procedure SideTabsChange(Sender: TObject);
    procedure SideSplitterMoved(Sender: TObject);
    procedure TocListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TocListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure actAddBookmarkExecute(Sender: TObject);
    procedure actJumpExecute(Sender: TObject);
    procedure BookmarkListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BookmarkListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure BookmarkListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure MenuBookmarkGoClick(Sender: TObject);
    procedure MenuBookmarkRenameClick(Sender: TObject);
    procedure MenuBookmarkDeleteClick(Sender: TObject);
    procedure NoticeBarClose(Sender: TObject; var AllowClose: Boolean);
    procedure actFindExecute(Sender: TObject);
    procedure actFindNextExecute(Sender: TObject);
    procedure actFindPrevExecute(Sender: TObject);
    procedure FindBoxInvokeSearch(Sender: TObject);
    procedure FindBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FindCloseButtonClick(Sender: TObject);
    procedure SearchListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure FormWindowStateChange(Sender: TObject);
    procedure actAutoTurnExecute(Sender: TObject);
    procedure actNextLineExecute(Sender: TObject);
    procedure actPrevLineExecute(Sender: TObject);
    procedure actNextPageExecute(Sender: TObject);
    procedure actPrevPageExecute(Sender: TObject);
    procedure actNextParagraphExecute(Sender: TObject);
    procedure actGotoStartExecute(Sender: TObject);
    procedure actGotoEndExecute(Sender: TObject);
    procedure actFullScreenExecute(Sender: TObject);
    procedure EdgeTimerTimer(Sender: TObject);
    procedure actCopyExecute(Sender: TObject);
    procedure actSelectAllExecute(Sender: TObject);
    procedure MenuFindSelectionClick(Sender: TObject);
    procedure MenuSpeakHereClick(Sender: TObject);
    procedure actSaveAsExecute(Sender: TObject);
    procedure actSpeakExecute(Sender: TObject);
    procedure SpeechTimerTimer(Sender: TObject);
    procedure actConvertNoneExecute(Sender: TObject);
    procedure actConvertSimplifiedExecute(Sender: TObject);
    procedure actConvertTraditionalExecute(Sender: TObject);
    procedure TrayIconClick(Sender: TObject);
    procedure MenuTrayShowClick(Sender: TObject);
    procedure actAboutExecute(Sender: TObject);
    procedure PageContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
  private
    type
      { Whether a book's file was there when the recent page last learned of it. }
      TFileState = record
        Path: string;
        Exists: Boolean;
      end;
    var
    FFullScreen: Boolean;         // full screen: the bars are hidden or over the page (SetFullScreen)
    FPreFullScreenMaximized: Boolean;   // the window was maximized when full screen began
    FOverlaySeen: array[TEdgeOverlay] of TDateTime;   // the pointer last on or near the bar
    FOverlayHeld: set of TEdgeOverlay;   // brought by a command: stays until the pointer has been on it
    FLastCursor: TPoint;          // where EdgeTick last saw the pointer
    FCursorMoved: TDateTime;      // when it last moved
    FClickArmed: Boolean;         // the left press on the page may still be a click that turns
    FClickFrom: TPoint;           // where it was pressed, in the view's client px
    FClickTime: TDateTime;        // when
    FSettings: TReaderSettings;
    FLibrary: TLibrary;
    FSession: TReaderSession;
    FView: TTyReaderView;
    FRecent: TBookRecords;     // the books behind RecentList's rows; empty for the hint row
    FFileStates: array of TFileState;   // the recent books' files looked for, kept for the run
    FUpdatingProgress: Boolean;
    FSettingsReadOnly: Boolean;   // settings.json could not be read: never write it this run
    FChapter: Integer;            // the TOC entry the view's place is in; -1 none
    FLastActivity: TDateTime;     // the last reading done in the view; 0 never
    FNewerReported: Boolean;      // rsLibraryNewer has been said
    FSetAsideSeen: Integer;       // the library's SetAsideCount already reported
    FSkipsReported: Boolean;      // rsLibrarySaveSkipped said for the current run of skipped saves
    FMarks: TBookmarks;           // the bookmarks behind BookmarkList's rows, in position order
    FDismissed: string;           // the notice the user closed; not shown again until a save works
    FHits: TSearchHits;           // the last search's hits in the open document, in order
    FHitsTruncated: Boolean;      // the search stopped at MaxSearchHits
    FCurrentHit: Integer;         // the hit gone to last; -1 none
    FSearched: Boolean;           // FSearchedQuery / FSearchedRegex were searched for in this document
    FSearchedQuery: string;
    FSearchedRegex: Boolean;
    FOnConfirm: TConfirmEvent;
    FOnInFront: TQueryEvent;
    FOnCopyText: TCopyTextEvent;
    FRecentRefreshes: Integer;
    { The shortcuts in effect: the settings' lists with every key on one command only
      (ApplyShortcuts). The reading commands' keys are only here, for ViewKeyDown. }
    FKeys: TShortcutMap;
    FCloseWaitMs: Integer;        // how long PersistState waits for the library's lock (CloseWaitMs)
    FCloseWaited: Boolean;        // PersistState has had its wait: FormDestroy after FormClose has none
    FSpeechEngine: TSpeechEngine; // CreateSpeechEngine's (EnsureSpeechEngine); owned; nil until then
    FSpeech: TSpeechReader;       // reads the open book aloud with it; owned; nil with no engine
    FSpeechQueued: Boolean;       // the first show queued the engine (FormShow)
    FSpeechMoving: Boolean;       // the page is moving to the chunk being read (SpeechProgress)
    FSpeechRestart: Boolean;      // the user moved the page while it was read aloud: the next
                                  // speech tick starts the reading there (SpeechTimerTimer)
    FInSpeechTimer: Boolean;      // inside SpeechTimerTimer (an engine may pump messages)
    // what the engine was last given (ApplySpeechSettings); FSpeechSet False: nothing yet
    FSpeechSet: Boolean;
    FSpeechVoice: string;
    FSpeechRate, FSpeechVolume: Integer;
    FHotKey: TGlobalHotKey;       // CreateGlobalHotKey's, for the boss key; owned
    FBossKeyTried: Word;          // the key last given to FHotKey.Register; 0 none (ApplyBossKey)
    FBossKeyClash: Word;          // the boss key a command's key has, said last (ApplyBossKey); 0 none
    FExiting: Boolean;            // a real exit is under way: the close is no trip to the tray
    FWindowHidden: Boolean;       // in the tray, or hidden by the boss key
    FTrayShown: Boolean;          // what SetTrayIconShown was last told
    FMenuBooks: array of string;  // the paths behind 最近阅读's rows (FillRecentMenu), by Tag
    FMenuPlace: Integer;          // where 从这里朗读 begins (PageContextPopup); -1 = the page
    FMenuMarks: array of Integer; // the places behind 书签's bookmark rows (FillBookmarkMenu), by Tag
    FRestSeconds: Integer;        // reading time counted towards the rest reminder (CountRestSecond)
    FRestCounted: TDateTime;      // when its last second was counted; 0 never
    FDialogs: Integer;            // modal windows of the page open now (BeginDialog)
    FEdgeWaits: set of TEdgeOverlay;   // taken away by its key with the pointer at its edge
    procedure ViewPositionChanged(Sender: TObject);
    procedure ViewResized(Sender: TObject);
    procedure ViewKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ViewMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    procedure ViewAutoTurnStopped(Sender: TObject);
    procedure ViewSelectionChanged(Sender: TObject);
    procedure UpdateAutoTurnButton;
    procedure UpdateHints;
    function HintName(ACommand: TCommand): string;
    function KeyText(ACommand: TCommand): string;
    function RecentEmptyText: string;
    function BookmarksEmptyText: string;
    procedure SyncProgress(AAutoMove: Boolean = False);
    function ProgressValue: Integer;
    function IdleStatusText: string;
    procedure SetStatusText(const AText: string);
    procedure ShowIdleStatus;
    procedure RefreshIdleStatus;
    procedure ReportLibraryState;
    procedure StoreSettings;
    procedure UpdateSidebar;
    procedure SelectSideList(AIndex: Integer);
    procedure FillTocList;
    procedure UpdateChapter;
    procedure FillBookmarkList;
    procedure SelectBookmark(AIndex: Integer);
    procedure RefillBookmarks(ARow: Integer);
    function SaveNow: Boolean;
    procedure RenameBookmarkQuery(AIndex: Integer);
    procedure GoToChapter(AIndex: Integer);
    procedure ClearSearch;
    procedure FillSearchList;
    procedure ShowCurrentHit;
    procedure GoToHit(AIndex: Integer; AWrapped: Boolean; ABackward: Boolean = False);
    procedure GoToSearchRow(ARow: Integer);
    procedure ShowFindBar;
    function SearchChanged: Boolean;
    procedure UpdateReadTime;
    procedure ShowReadingPage(AReading: Boolean; ARefresh: Boolean = True);
    { The library read again and the recent page's rows rebuilt from it. A book whose file was
      not looked for yet this run is looked for now when AProbe, and that is kept for the rest
      of the run; without AProbe (the window coming to the front) it is shown as there. Only
      opening a book (OpenBookFile) learns its file's state again. }
    procedure RefreshRecentList(AProbe: Boolean = True);
    function FileStateIndex(const APath: string): Integer;
    procedure NoteFileState(const APath: string; AExists: Boolean);
    { The recent row's "file missing" mark for APath, as RefreshRecentList says. }
    function BookFileMissing(const APath: string; AProbe: Boolean): Boolean;
    procedure RefreshEncodingMenu;
    procedure UpdateModeButton;
    procedure UpdateClock;
    procedure GiveKeysTo(AControl: TWinControl);
    procedure FocusView;
    procedure OpenRecent(AIndex: Integer);
    procedure RemoveRecent(AIndex: Integer);
    function Confirm(const AText: string): Boolean;
    procedure RestoreWindowPlacement;
    procedure StoreWindowPlacement;
    procedure ApplyLook(const ASettings: TReaderSettings);
    function WriteSettings: string;
    function LoadWarning(ASettingsResult, ALibraryResult: TJsonLoadResult): string;
    procedure SettingsDialogChanged(Sender: TObject; const ASettings: TReaderSettings);
    procedure SettingsDialogSave(Sender: TObject);
    function SidebarRoom: Integer;
    procedure FocusPage;
    function HandleEscape: Boolean;
    function FullScreenEscape(var Key: Word; Shift: TShiftState): Boolean;
    procedure EnterFullScreenLayout;
    procedure LeaveFullScreenLayout;
    procedure UpdateFullScreenButton;
    function OverlayBar(AOverlay: TEdgeOverlay): TWinControl;
    function OverlayBounds(AOverlay: TEdgeOverlay): TRect;
    function OverlayAllowed(AOverlay: TEdgeOverlay): Boolean;
    function AtEdge(AOverlay: TEdgeOverlay; const P: TPoint): Boolean;
    function OnOverlay(AOverlay: TEdgeOverlay; const P: TPoint): Boolean;
    procedure ShowOverlay(AOverlay: TEdgeOverlay);
    procedure HideOverlay(AOverlay: TEdgeOverlay);
    procedure PlaceOverlays;
    function FormRect(AControl: TControl): TRect;
    function PointerOverPage(const P: TPoint): Boolean;
    procedure ShowPointer;
    procedure ViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure ViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure ViewMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    function WasInFront: Boolean;
    function NearPress(const P: TPoint): Boolean;
    procedure UpdateScrollBar(AReading: Boolean);
    function ReadingAloud: Boolean;
    procedure StartSpeech(APos: Integer = -1);
    procedure StopSpeech;
    procedure UpdateSpeechButton;
    procedure ApplySpeechSettings;
    procedure SpeechProgress(Sender: TObject; APos: Integer);
    procedure SpeechFinished(Sender: TObject);
    procedure SpeechFailed(Sender: TObject);
    procedure SettingsDialogSample(Sender: TObject);
    procedure ApplyConversion(AMode: THanConversion);
    procedure UpdateConversionActions;
    procedure ChooseConversion(AMode: THanConversion);
    function BookmarkWords(const AMark: TBookmark): UnicodeString;
    procedure UpdateTrayIcon;
    procedure UpdateTrayHint;
    procedure ApplyBossKey;
    procedure BossKeyFired(Sender: TObject);
    procedure PutInTray;
    procedure HideWindow;
    procedure StopForExit;
    function BookmarkRowText(const AMark: TBookmark): string;
    procedure FillRecentMenu;
    procedure FillBookmarkMenu;
    procedure RecentMenuItemClick(Sender: TObject);
    procedure BookmarkMenuItemClick(Sender: TObject);
    procedure ShowReadingKeysInMenu(AItem: TMenuItem);
    procedure CountRestSecond(ANow: TDateTime);
    procedure CreateSpeechLater(Data: PtrInt);
    procedure BeginDialog;
    procedure EndDialog;
    procedure EndLostDrag;
  protected
    { The settings dialog, loaded and connected; the caller shows and frees it. }
    function CreateSettingsDialog: TSettingsForm;
    { The TOC rules dialog, loaded with the open book's text and rule; the caller shows and
      frees it. }
    function CreateTocRulesDialog: TTocRulesForm;
    { The open OpenBookFile asks the session for (APath absolute), at the time now. Virtual so
      that a test can make it raise, as an open out of memory does. }
    function OpenInSession(const APath: string; out AError: TSessionError): Boolean; virtual;
    { The search RunSearch runs in the open document, under the hourglass (FindAll). Virtual
      so that a test can see the pointer while it runs. }
    function FindHits(const AQuery: UnicodeString; ARegex: Boolean; out AHits: TSearchHits;
      out ATruncated: Boolean; out AError: string): Boolean; virtual;
    { Asks for the file actSaveAs saves the book as, offering AFileName (absolute), which it
      sets to the file chosen; False when the user cancels. The save dialog; virtual so that a
      test can see the file offered and answer without one. }
    function ChooseSaveFile(var AFileName: string): Boolean; virtual;
    { Asks for the book actOpen opens (the open dialog); False when the user cancels. Virtual so
      that a test can answer without a dialog. }
    function ChooseOpenFile(out AFileName: string): Boolean; virtual;
    { ADialog shown modal (the TOC rules, the settings); its modal result.
      Virtual so that a test can answer without showing it. }
    function RunModal(ADialog: TCustomForm): Integer; virtual;
    { A line of text asked for (jump, rename a bookmark) in TyInputQuery; False when cancelled.
      Virtual so that a test can answer without a dialog. }
    function AskText(const ATitle, APrompt: string; var AValue: string): Boolean; virtual;
    { The engine the window reads aloud with, made once (EnsureSpeechEngine: after the window
      first shows, or when speech or the settings dialog needs it before) and owned by the window:
      the platform's (CreatePlatformSpeech). Virtual so that a test can give a fake one, which
      never makes a sound. One that is not Available hides the speech command and the settings
      dialog's speech page. }
    function CreateSpeechEngine: TSpeechEngine; virtual;
    { The global key the boss key is registered with, made once in FormCreate (AOnFire is the
      window's) and owned by the window: a TGlobalHotKey. Virtual so that a test can give one
      that registers nothing. }
    function CreateGlobalHotKey(AOnFire: TNotifyEvent): TGlobalHotKey; virtual;
    { The window on the screen (shown, out of the minimized state, in front) or off it (hidden,
      task bar button and all). Virtual so that a test can see it done without a window. }
    procedure SetWindowShown(AShown: Boolean); virtual;
    { The tray icon in the notification area or out of it (TrayIcon.Visible). Virtual so that a
      test can see it done without an icon. }
    procedure SetTrayIconShown(AShown: Boolean); virtual;
    { A modal window of this program is open (Screen.GetCurrentModalForm): the boss key and the
      bars over the page in full screen (EdgeTick) wait for it to close. Virtual so that a test can
      say one is. }
    function ModalOpen: Boolean; virtual;
    { Saves everything a later run needs; FormClose (a real exit) and FormDestroy each do it, so
      either alone is enough. The library waits up to CloseWaitMs for another copy's save to end,
      the first time only: after a save that wrote there is nothing left to write, and a lock that
      outlasted that wait is tried once more, not waited for again. The book is closed. The
      failure as status text, '' when everything was saved (or the library's save skipped).
      Virtual so that a test can see what still runs when it starts. }
    function PersistState: string; virtual;
    { Shows the About dialog, AboutDialog, which actAbout has filled. Virtual so that a test can
      see what it says without showing it. }
    procedure ExecuteAboutDialog; virtual;
  public
    { The warning strip above the page; it stays until the user closes it. Text said while
      it shows is added to it, once. '' says nothing. }
    procedure ShowNotice(const AText: string);
    { A message in the status line; the idle text comes back after five seconds. }
    procedure ShowStatus(const AText: string);
    { 0 the chapters, 1 the bookmarks, 2 the search results; shows the sidebar. The first two
      are kept for the next run (SidebarTab), the search results never. In full screen only the
      tab is chosen, in the sidebar the left edge brings: it does not come over the page, and
      the sidebar's setting, which is the window's out of full screen, stays as it is. }
    procedure ShowSideTab(AIndex: Integer);
    { One second of reading, counted when a book is open and either it is read aloud (wherever
      the window is: in the background, minimized, in the tray -- listening is reading) or
      AActive (the application has the focus), the window is not minimized, and the view is
      turning its pages by itself or the user's last reading in it was at most five minutes
      before ANow. }
    procedure AccrueReading(AActive: Boolean; ANow: TDateTime);
    { Bookmark the view's place. False when no book is open or one is already there (said in
      the status line). The row index is the one in BookmarkList. }
    function AddBookmarkHere: Boolean;
    { Finds the chapters with APattern ('' = automatic), stores it for the book and fills
      the chapter list; what the TOC rules dialog's OK does. False, with the reason in the
      status line, when no book is open or the pattern does not compile: nothing changes. }
    function ApplyTocPattern(const APattern: UnicodeString): Boolean;
    function RenameBookmarkAt(AIndex: Integer; const AName: string): Boolean;
    function DeleteBookmarkAt(AIndex: Integer): Boolean;
    procedure GoToBookmarkAt(AIndex: Integer);
    { Percentage ('35%') or character number; False + status text when not understood. }
    function JumpTo(const AInput: string): Boolean;
    { Searches the open book (AQuery as UTF-8; a regex when ARegex) and goes to the first hit
      at or after the view's place, wrapping. The hits fill the search tab, which is shown.
      False, with the results cleared, when no book is open, AQuery is empty or the pattern
      does not compile (said in the status line). True with no hits says so in the bar. }
    function RunSearch(const AQuery: string; ARegex: Boolean): Boolean;
    { The first hit after the view's place / the last one before it, wrapping (said in the
      status line); nothing without hits. Going to a hit shows the bar. }
    procedure FindNext;
    procedure FindPrev;
    { Hides the bar and the highlight and gives the view the keys; the hits stay until the
      document changes. }
    procedure CloseFindBar;
    property SearchHits: TSearchHits read FHits;
    property CurrentHit: Integer read FCurrentHit;
    { False + status text on failure, an exception out of the open included; never a dialog. }
    function OpenBookFile(const APath: string): Boolean;
    procedure CloseBook;                                    // back to the recent-books page
    { To controller, view, scroll bar (ApplyLook), then saved (StoreSettings). The settings
      dialog applies with ApplyLook alone and has the save done when its edits stop. }
    procedure ApplySettings(const ASettings: TReaderSettings);
    property Settings: TReaderSettings read FSettings;
    property View: TTyReaderView read FView;
    property Session: TReaderSession read FSession;
    { Asked before a book is removed from the recent list, and by the settings dialog before a
      key moves from one command to another; nil asks with a dialog. Tests set it so that no
      dialog shows. }
    property OnConfirm: TConfirmEvent read FOnConfirm write FOnConfirm;
    { How many times the recent list was rebuilt. }
    property RecentRefreshes: Integer read FRecentRefreshes;
    { The action of ACommand; every command has one of its own. }
    function ActionOf(ACommand: TCommand): TAction;
    { The settings' shortcuts put in effect: a global command's on its action (ShortCut, the
      others in SecondaryShortCuts); a reading command's in the page's key table only, its
      action keeping ShortCut = 0, so the find box and the lists keep their keys. A key two
      commands list is the first one's in TCommand order; a key that types or edits is never a
      global command's (ShortcutAllowedFor). The hints and the rows of the empty lists follow.
      ApplySettings and the settings dialog's changes run it. }
    procedure ApplyShortcuts;
    { '查找 (Ctrl+F)': the name the command's button shows as its hint and its first shortcut
      in effect; the name alone when it has none. }
    function ShortcutHint(ACommand: TCommand): string;
    { What the window's change to AState means for the page: minimized, auto turning waits;
      shown again, it goes on. OnWindowStateChange runs it; public for the tests. }
    procedure WindowStateChanged(AState: TWindowState);
    { The user's last reading in the view (a key, the wheel, a move not made by auto turning);
      0 never. Writable for the tests. }
    property LastActivity: TDateTime read FLastActivity write FLastActivity;
    { Full screen on or off (actFullScreen, Esc). On: the window covers its monitor (TTyForm's
      wsFullScreen) and the title bar, the status bar and the sidebar are hidden; the page is laid
      out once, at the new size. Off: the window state from before (normal or maximized) and the
      bars laid out as before, the sidebar as its setting says. }
    procedure SetFullScreen(AOn: Boolean);
    property IsFullScreen: Boolean read FFullScreen;
    { What EdgeTimer does every 100 ms in full screen, with the pointer in the form's client
      coordinates: a bar comes over the page when the pointer reaches its edge (the left one only
      with a book open) and goes once the pointer has been off it, and 8 px round it, for more
      than 500 ms; one a command brought (the sidebar by its key) stays until the pointer has
      been on it, and goes as the others from then on; one its key took away with the pointer at
      its edge comes again only once the pointer has left the edge. The pointer resting on the
      page 3 s is hidden. Nothing when not in full screen, nor while a modal window is open
      (ModalOpen). Public for the tests. }
    procedure EdgeTick(const ACursor: TPoint; ANow: TDateTime);
    { A press and a release of a mouse button at P on the page (the view's client px) at ANow.
      With ClickToTurn on and no text marked, a left click turns a page: back when pressed on the left third of the
      page, on elsewhere. A click is released within 400 ms of its press, at most 4 px (logical)
      from it either way, and never dragged further in between (the view's OnMouseMove); a longer
      press is a hold (it pauses auto turning) and its release turns nothing. Nor does a press
      that brought the window to the front (OnInFront). The right button is the menu's. The
      view's OnMouseDown and OnMouseUp run them with the time now; public for the tests. }
    procedure PagePress(AButton: TMouseButton; const P: TPoint; ANow: TDateTime);
    procedure PageRelease(AButton: TMouseButton; const P: TPoint; ANow: TDateTime);
    { What the page menu about to pop up at P of Sender's client area is about; (-1, -1) for the
      menu key. PageContextPopup's work; public for the tests. }
    procedure MenuPlaceAt(Sender: TObject; const P: TPoint);
    { Asked at a left press on the page: was the window in front before it? nil asks
      Application.Active, which the win32 widgetset brings up to date only once the press that
      activated the window has been handled (WM_ACTIVATEAPP queues it), so at that press it
      still says how things were before. Tests set it. }
    property OnInFront: TQueryEvent read FOnInFront write FOnInFront;
    { Writes the open book's normalized text to AFileName: UTF-8 without a byte order mark, its
      lines broken by LineEnding, through a temporary file put in the target's place
      (SaveTextAtomic; the folder must exist); a read-only file is left as it is, with a notice. Over the book's own file it stays that book: read
      as UTF-8 from then on, the next open finds it by its path, with the same text, the place
      and the bookmarks where they were. Said in the status line; False, the reason as a notice,
      when the save fails; False without a book. actSaveAs runs it with the file asked for. }
    function SaveBookAs(const AFileName: string): Boolean;
    { Puts AText (UTF-8) on the clipboard: through OnCopyText, else on the system's. }
    procedure CopyText(const AText: string);
    { What CopyText puts the text on the clipboard with; nil is the system clipboard. Tests set
      it, so that no test touches the real one. }
    property OnCopyText: TCopyTextEvent read FOnCopyText write FOnCopyText;
    { How long closing the window (FormClose, else FormDestroy) waits for another copy's save to
      end before it gives up saving the library: DefaultCloseWaitMs, longer than the periodic
      saves' LibrarySaveWaitMs, since a save skipped then is the last. Waited for once: the
      other of the two saves makes one try. Tests shorten it. }
    property CloseWaitMs: Integer read FCloseWaitMs write FCloseWaitMs;
    { Reads the open book aloud (actSpeak): from the first character of the page, the page
      following the chunk being read; auto turning and reading aloud stop each other. Stopped
      before the document goes (another book, closing it, another encoding or conversion) and
      when the window closes; reading on while minimized. nil until the engine is made
      (EnsureSpeechEngine). }
    property Speech: TSpeechReader read FSpeech;
    { The boss key's press (the global key's OnFire): with the window on the screen, auto
      turning and the reading aloud stop and the window is hidden; hidden, it comes back as it
      was, without them. Nothing while a modal window is open (ModalOpen) or the program is
      exiting. Public for the tests. }
    procedure BossKeyPressed;
    { The window back from the tray or the boss key, in front; what a click on the tray icon and
      the tray menu's 显示窗口 do. A window that was not hidden comes to the front. }
    procedure RestoreWindow;
    { The system is shutting down: a real exit, whatever CloseToTray says, that waits at most
      SessionEndWaitMs (2 s) for another copy's lock on the library. Application's end of
      session handler (LCL's OnEndSession: WM_ENDSESSION on Windows; the Cocoa and Qt widgetsets
      say it too, GTK does not); public for the tests. }
    procedure SessionEnding(Sender: TObject);
    { Hidden in the tray (the close button with CloseToTray) or by the boss key. }
    property WindowHidden: Boolean read FWindowHidden;
    { The tray icon is in the notification area: with ShowTrayIcon, with the boss key on (where
      the platform has global keys), and while the window is hidden; never once exiting. }
    property TrayIconShown: Boolean read FTrayShown;
    property GlobalHotKey: TGlobalHotKey read FHotKey;
    { The speech engine (CreateSpeechEngine) and its reader made now if they are not yet: what
      the first show queues (the platform's engine takes a while to make), and what the speech
      command and the settings dialog do when they need it before. An engine that is not
      Available hides the speech command (the button, the menus). Nothing once exiting. }
    procedure EnsureSpeechEngine;
    { The reading time counted towards the rest reminder since it last spoke: a second counted as
      reading (AccrueReading) adds one while RestReminder is on; RestHours hours of them show
      rsRestReminder once and start it again, and so do ten minutes with no second counted, or
      the reminder turned off. }
    property RestSeconds: Integer read FRestSeconds;
  end;

{ How long a book has been read, for the status bar. }
function ReadTimeText(ASeconds: Integer): string;
{ The license's whole text, from the file AFileName; 'Apache-2.0' when it cannot be read. }
function LicenseText(const AFileName: string): string;

var
  MainForm: TMainForm;
  { The book to open at start-up, absolute; set by the program from its command line.
    Empty: the last book read, when the settings say so. }
  StartupBookPath: string = '';

implementation

uses
  Clipbrd,
  tyControls.Controller,
  tyreader.paths, tyreader.encoding, tyreader.formats, tyreader.toc, tyreader.textdoc,
  tyreader.platform.speech, tyreader.version, tyreader.strings;

{$R *.lfm}

{ The words for a session's failure on the file at APath: its kind, and the file's name. }
function SessionErrorText(AError: TSessionError; const APath: string): string;
var
  Name: string;
begin
  Name := ExtractFileName(ExcludeTrailingPathDelimiter(APath));
  case AError of
    seMissing: Result := Format(rsFileMissing, [Name]);
    seUnreadable: Result := Format(rsFileUnreadable, [Name]);
    seBadFormat: Result := Format(rsFileBadFormat, [Name]);
    seNoBook: Result := rsNoBookOpen;
  else
    Result := '';
  end;
end;

const
  ProgressScale = 10000;
  MaxRecent = 50;
  ReadingIdleSeconds = 300;   // longer without reading in the view counts as away
  SkippedSavesToSay = 3;   // skipped library saves in a row (about 30 s of SaveTimer) that are said
  MinColumnWidth = 320;    // logical px the reading column keeps beside the sidebar
  EdgeZone = 4;            // logical px at a full-screen edge that bring its bar
  OverlayMargin = 8;       // logical px round a bar over the page that still count as on it
  OverlayLingerMs = 500;   // a bar over the page goes once the pointer has been off it this long
  PointerRestMs = 3000;    // the pointer resting on the page in full screen this long is hidden
  ClickSlop = 4;           // logical px a click on the page may move between press and release
  MaxFindSelection = 100;  // characters of the text marked that 查找所选文字 looks for
  ClickMs = 400;           // a press on the page held longer is a hold, not a click
  SearchTab = 2;           // the sidebar's search results: shown for a search, never kept
  DefaultCloseWaitMs = 10000;   // closing waits this long for another copy's save (CloseWaitMs)
  SessionEndWaitMs = 2000;   // at the end of the session: Windows gives a program about 5 s
  MaxMenuBooks = 10;       // 最近阅读's rows
  MaxMenuBookmarks = 20;   // 书签's bookmark rows
  RestIdleSeconds = 600;   // this long with no reading time counted starts the rest count again
  LicenseName = 'Apache-2.0';
  LicenseResource = 'LICENSE';   // the LICENSE file, put in the program by TyReader.lpi
  RCDataResource = PChar(PtrUInt(10));   // RT_RCDATA, a resource type of raw bytes

function PercentText(AProgress: Double): string;
var
  Fmt: TFormatSettings;
begin
  Fmt := DefaultFormatSettings;
  Fmt.DecimalSeparator := '.';
  Result := FormatFloat('0.00', AProgress * 100, Fmt) + '%';
end;

function LicenseText(const AFileName: string): string;
var
  S: TFileStream;
begin
  Result := '';
  try
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
    try
      SetLength(Result, S.Size);
      if S.Size > 0 then
        S.ReadBuffer(Result[1], S.Size);
    finally
      S.Free;
    end;
  except
    on Exception do
      Result := '';
  end;
  if Trim(Result) = '' then
    Result := LicenseName;
end;

{ The LICENSE file the build put in the program's resources; '' when it is not there (a test
  runner, a build without it). }
function ResourceLicenseText: string;
var
  S: TResourceStream;
begin
  Result := '';
  if System.FindResource(HInstance, LicenseResource, RCDataResource) = 0 then
    Exit;
  try
    S := TResourceStream.Create(HInstance, LicenseResource, RCDataResource);
    try
      SetLength(Result, S.Size);
      if S.Size > 0 then
        S.ReadBuffer(Result[1], S.Size);
    finally
      S.Free;
    end;
  except
    on Exception do
      Result := '';
  end;
end;

{ A caption shown as it is: an '&' in it is no access key. }
function MenuCaption(const AText: string): string;
begin
  Result := StringReplace(AText, '&', '&&', [rfReplaceAll]);
end;

function ReadTimeText(ASeconds: Integer): string;
begin
  if ASeconds < 60 then
    Result := rsReadLessThanAMinute
  else if ASeconds < 3600 then
    Result := Format(rsReadMinutes, [ASeconds div 60])
  else
    Result := Format(rsReadHours, [ASeconds div 3600, ASeconds mod 3600 div 60]);
end;

{ The words of a bookmark's row (TMainForm.BookmarkWords) with blanks collapsed and cut short,
  so the percentage after them stays in the narrow sidebar. }
function BookmarkLabel(const ASrc: UnicodeString): string;
const
  MaxChars = 12;
var
  Src, Dst: UnicodeString;
  I: Integer;
begin
  Src := ASrc;
  Dst := '';
  for I := 1 to Length(Src) do
    if (Src[I] <= ' ') or (Src[I] = #$3000) then
    begin
      if (Dst <> '') and (Dst[Length(Dst)] <> ' ') then
        Dst := Dst + ' ';
    end
    else
      Dst := Dst + Src[I];
  Dst := Trim(Dst);
  if Length(Dst) > MaxChars then
    Dst := Copy(Dst, 1, MaxChars) + #$2026;
  Result := UTF8Encode(Dst);
end;

{ TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
var
  SettingsResult: TJsonLoadResult;
  Book: string;
  Last: TBookRecords;
begin
  SettingsResult := LoadSettings(SettingsFileName, FSettings);
  // an intact file that could not be read now must not be replaced by defaults
  FSettingsReadOnly := SettingsResult = jlUnreadable;
  FLibrary := TLibrary.Create(LibraryFileName);
  FSession := TReaderSession.Create(FLibrary);
  FChapter := -1;
  FCurrentHit := -1;
  FCloseWaitMs := DefaultCloseWaitMs;

  FView := TTyReaderView.Create(Self);
  FView.Visible := False;
  // the designed size until the first layout pass, so a window that is never shown pages sensibly
  FView.SetBounds(0, 0, ReadHost.ClientWidth, ReadHost.ClientHeight);
  FView.Align := alClient;
  FView.Parent := ReadHost;
  // the page menu is no control's PopupMenu: LCL asks a control's menu for shortcuts, and the
  // reading commands' keys shown in it must act on the page only (ViewKeyDown)
  FView.OnContextPopup := @PageContextPopup;
  FView.OnPositionChanged := @ViewPositionChanged;
  FView.OnResize := @ViewResized;
  FView.OnKeyDown := @ViewKeyDown;
  FView.OnMouseWheel := @ViewMouseWheel;
  FView.OnMouseMove := @ViewMouseMove;
  FView.OnMouseDown := @ViewMouseDown;
  FView.OnMouseUp := @ViewMouseUp;
  FView.OnAutoTurnStopped := @ViewAutoTurnStopped;
  FView.OnSelectionChanged := @ViewSelectionChanged;

  // the speech engine comes after the window first shows (FormShow): the command shows till then
  // before ApplyLook, which registers the boss key
  FHotKey := CreateGlobalHotKey(@BossKeyFired);
  if not Application.Icon.Empty then
    TrayIcon.Icon.Assign(Application.Icon);
  UpdateTrayHint;
  // shutting down is a real exit, also for a window in the tray
  Application.AddOnEndSessionHandler(@SessionEnding);

  OpenDlg.Filter := rsBookFilter;
  OpenDlg.Title := rsOpenDialogTitle;
  SaveDlg.Filter := rsSaveAsFilter;
  SaveDlg.Title := rsSaveAsTitle;
  // the actions' hints come with their shortcuts (ApplyLook -> ApplyShortcuts)
  FindBox.TextHint := rsFindBoxHint;
  RegexButton.Hint := rsHintRegex;
  FindCloseButton.Hint := rsHintCloseFind;
  NoticeBar.OnClose := @NoticeBarClose;

  RestoreWindowPlacement;
  ApplyLook(FSettings);
  AllowDropFiles := True;
  UpdateClock;
  // the book to open is known before any page shows: the recent list is built only when
  // that page is
  Book := StartupBookPath;
  if (Book = '') and FSettings.RestoreLastBook then
  begin
    Last := FLibrary.Recent(1);
    if Length(Last) > 0 then
      Book := Last[0].Path;
  end;
  ShowReadingPage(False, Book = '');
  ShowIdleStatus;

  // said once, here: what went wrong loading or saving
  ShowNotice(LoadWarning(SettingsResult, FLibrary.LoadResult));
  ReportLibraryState;
  StoreSettings;
  if Book <> '' then
    OpenBookFile(Book);   // a failure says why in the status line
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  Application.RemoveAsyncCalls(Self);   // the engine the first show queued, not made yet
  Application.RemoveOnEndSessionHandler(@SessionEnding);
  FreeAndNil(FHotKey);   // lets go of the boss key
  // nothing may reach the session once it is gone
  SaveTimer.Enabled := False;
  ClockTimer.Enabled := False;
  StatusTimer.Enabled := False;
  EdgeTimer.Enabled := False;
  SpeechTimer.Enabled := False;
  if FSpeech <> nil then
  begin
    FSpeech.OnProgress := nil;
    FSpeech.OnFinished := nil;
    FSpeech.OnFailed := nil;
    // FormClose stopped it while the engine could still be reached (COM is gone by now on
    // Windows, which the engine allows for); a window freed without closing stops it here
    if FSpeech.Active then
      FSpeech.Stop;
  end;
  if FView <> nil then
  begin
    FView.StopAutoTurn;   // the view's own timer
    FView.OnAutoTurnStopped := nil;
  end;
  if FSession <> nil then
    PersistState;   // a failure has nobody left to tell
  if FView <> nil then
  begin
    FView.OnResize := nil;
    FView.OnPositionChanged := nil;
    FView.OnSelectionChanged := nil;
    FView.OnKeyDown := nil;
    FView.OnMouseWheel := nil;
    FView.OnMouseMove := nil;
    FView.OnMouseDown := nil;
    FView.OnMouseUp := nil;
  end;
  FreeAndNil(FSession);
  FreeAndNil(FLibrary);
  FreeAndNil(FSpeech);
  FreeAndNil(FSpeechEngine);
end;

{ With CloseToTray the close button (or Alt+F4) puts the window in the tray, its book open.
  Otherwise -- and for 退出, the tray's 退出 and the system shutting down, which say FExiting --
  it is a real exit: everything that runs stops and the window goes before the save, which may
  wait for another copy (PersistState). The reading aloud stops here, not later: the platform's
  engine may be out of reach by FormDestroy. }
procedure TMainForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if not FExiting and FSettings.CloseToTray then
  begin
    CloseAction := caNone;
    PutInTray;
    Exit;
  end;
  FExiting := True;
  StopForExit;
  ShowNotice(PersistState);
end;

{ The speech engine is made after the window first shows, from the message loop: the platform's
  takes a while to make, which the start need not wait for. }
procedure TMainForm.FormShow(Sender: TObject);
begin
  if FSpeechQueued then
    Exit;
  FSpeechQueued := True;
  Application.QueueAsyncCall(@CreateSpeechLater, 0);
end;

procedure TMainForm.CreateSpeechLater(Data: PtrInt);
begin
  EnsureSpeechEngine;
end;

{ Another copy may have moved a book on while this window was in the background. Its files are
  not looked for: one on a share out of reach would stall every switch to the window. }
procedure TMainForm.FormActivate(Sender: TObject);
begin
  if RecentList.Visible then
    RefreshRecentList(False);
end;

{ A narrower window narrows the sidebar (UpdateSidebar); in full screen the bars over the page
  follow the window's size. }
procedure TMainForm.FormResize(Sender: TObject);
begin
  if FView = nil then
    Exit;   // the form file is still being read
  SyncProgress;
  if FFullScreen then
    PlaceOverlays
  else
    UpdateSidebar;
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
  Error, Path: string;
  Kind: TSessionError;
  Place: Integer;
  Shown: TTextDoc;
begin
  // the library keeps the path; a relative one would not be found from elsewhere
  Path := ExpandFileName(APath);
  StopSpeech;   // the reader lets go of the document, as the view does
  // the session frees the current document once the new one has loaded: the view lets go
  // of it first
  Shown := FSession.Doc;
  Place := FView.Position;
  FView.SetDoc(nil, 0);
  try
    Result := OpenInSession(Path, Kind);
    Error := SessionErrorText(Kind, Path);
  except
    // out of memory on a very large file: a failure like the ones the session reports, so the
    // page is never left blank
    on E: Exception do
    begin
      Result := False;
      Error := Format(rsOpenFailed, [E.Message]);
    end;
  end;
  // what the recent page says of the file from now on: there when it opened; else looked for
  NoteFileState(Path, Result or FileExists(Path));
  ReportLibraryState;   // the open read the library and saved it
  // also when the session had taken the new book before an error (out of memory building its
  // chapters): that book is the open one, and the old document is gone (both were alive at the
  // swap, so a new one is never at the old one's address)
  if Result or (FSession.Doc <> Shown) then
  begin
    FView.SetDoc(FSession.Doc, FSession.StartPos);
    ClearSearch;
    FillTocList;
    FillBookmarkList;
    ShowReadingPage(True);
    Caption := Format(rsTitleWithBook, [FSession.Book.Title]);
    UpdateTrayHint;
    FLastActivity := Now;
    ShowIdleStatus;
    UpdateReadTime;
    FocusView;
    if not Result then
      ShowStatus(Error);
  end
  else if FSession.IsOpen then
  begin
    // the book being read is still open: back on screen where it was, its hits still good
    FView.SetDoc(FSession.Doc, Place);
    ShowCurrentHit;
    ShowReadingPage(True);
    ShowStatus(Error);
  end
  else
  begin
    ClearSearch;
    ShowReadingPage(False);
    Caption := rsAppTitle;
    UpdateTrayHint;
    ShowStatus(Error);
  end;
end;

function TMainForm.OpenInSession(const APath: string; out AError: TSessionError): Boolean;
begin
  Result := FSession.Open(APath, Now, AError);
end;

procedure TMainForm.CloseBook;
var
  Failure: string;
begin
  StopSpeech;
  FView.SetDoc(nil, 0);
  Failure := '';
  try
    FSession.Close;
  except
    on E: Exception do
      Failure := Format(rsSaveFailed, [E.Message]);
  end;
  ReportLibraryState;
  ClearSearch;
  FillTocList;
  FillBookmarkList;
  Caption := rsAppTitle;
  UpdateTrayHint;
  ShowReadingPage(False);
  ShowNotice(Failure);
  ShowIdleStatus;
  UpdateReadTime;
end;

procedure TMainForm.ApplySettings(const ASettings: TReaderSettings);
begin
  ApplyLook(ASettings);
  StoreSettings;
end;

{ Everything ApplySettings does but the save. }
procedure TMainForm.ApplyLook(const ASettings: TReaderSettings);
begin
  FSettings := ASettings;
  TyDefaultController.ThemeName := FSettings.ThemeName;
  TyDefaultController.Mode := FSettings.ThemeMode;
  FView.MarksByClicks := not FSettings.ClickToTurn;   // there the first click has turned the page
  FView.ApplySettings(FSettings);
  UpdateScrollBar(FView.HasDoc);
  ApplyShortcuts;
  UpdateModeButton;
  // the tab kept is the chapters' or the bookmarks' (SideTabsChange); an older build kept the
  // search results too, which a new run has none of
  if FSettings.SidebarTab = SearchTab then
    FSettings.SidebarTab := 0;
  // search results in front stay there while the look changes (the settings dialog)
  if SideTabs.TabIndex <> SearchTab then
  begin
    SideTabs.TabIndex := FSettings.SidebarTab;
    SelectSideList(FSettings.SidebarTab);
  end;
  UpdateSidebar;   // its width too
  ApplySpeechSettings;
  ApplyConversion(HanConversionFromKey(FSettings.HanConversion));
  ApplyBossKey;
  UpdateTrayIcon;
  if not FSettings.RestReminder then
    FRestSeconds := 0;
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

{ A move the user made is reading; one auto turning or the reading aloud made is not
  (AccrueReading counts them by themselves). The reading aloud follows the user's move, from
  the next speech tick: never from inside the move, which may be the reader's own callback. }
procedure TMainForm.ViewPositionChanged(Sender: TObject);
var
  Auto: Boolean;
begin
  Auto := FView.LastMoveWasAuto or FSpeechMoving;
  SyncProgress(Auto);
  if FView.HasDoc and not Auto then
  begin
    FLastActivity := Now;
    if ReadingAloud then
      FSpeechRestart := True;
  end;
  UpdateChapter;
end;

procedure TMainForm.ViewResized(Sender: TObject);
begin
  SyncProgress;
end;

{ A key or the wheel in the view is reading, even where it does not move the page. Esc closes
  the find bar while it shows, else leaves full screen (HandleEscape, after the marked text). A reading command's key,
  the whole combination with its modifiers, runs that command's action: those keys are on no
  action, so they act here only, while the page has the focus. }
procedure TMainForm.ViewKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Command: TCommand;
begin
  FLastActivity := Now;
  if (Key = VK_ESCAPE) and (Shift = []) and HandleEscape then
    Key := 0
  // the same reading of a key as the action list's (TCustomActionList.IsShortCut)
  else if (Key <> 0) and FindShortcutOwner(FKeys, KeyToShortCut(Key, Shift), Command)
    and (Command in ReadingCommands) then
  begin
    Key := 0;
    if (Command = cmCopy) and FView.HasDoc and not FView.HasSelection then
      ShowStatus(rsNothingSelected)
    else
      ActionOf(Command).Execute;
  end;
end;

procedure TMainForm.ViewMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  FLastActivity := Now;   // Handled stays False: the view scrolls
end;

{ A press dragged further than ClickSlop from where it went down is no click (PageRelease). In
  full screen a move on the page shows a hidden pointer, and a bar at its edge, at once rather
  than at the next EdgeTimer tick. }
procedure TMainForm.ViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
begin
  if FClickArmed and not NearPress(Point(X, Y)) then
    FClickArmed := False;
  if not FFullScreen then
    Exit;
  R := FormRect(FView);
  EdgeTick(Point(R.Left + X, R.Top + Y), Now);
end;

{ Brings the session and the progress controls to where the view is. Setting the two
  controls does not move the view back. AAutoMove: for a move auto turning or the reading aloud
  made, which is nobody's use of the scroll bar: its thumb follows without bringing back a bar
  that faded out or starting a shown one's idle time again (SetPositionSnapped, AWake False). A
  move the user made sets Position, which does both. }
procedure TMainForm.SyncProgress(AAutoMove: Boolean);
var
  Value: Integer;
begin
  if FView = nil then
    Exit;
  if FView.HasDoc then
  begin
    FSession.NotePosition(FView.Position);
    PercentLabel.Caption := PercentText(FView.Progress);
  end
  else
    PercentLabel.Caption := '';
  Value := ProgressValue;
  FUpdatingProgress := True;
  try
    ProgressTrack.Position := Value;
    if AAutoMove then
      ReadScroll.SetPositionSnapped(Value, False)
    else
      ReadScroll.Position := Value;
  finally
    FUpdatingProgress := False;
  end;
end;

{ The progress controls' value for the view's place. }
function TMainForm.ProgressValue: Integer;
begin
  if FView.HasDoc then
    Result := Round(FView.Progress * ProgressScale)
  else
    Result := 0;
end;

procedure TMainForm.ProgressTrackChange(Sender: TObject);
begin
  if FUpdatingProgress or (FView = nil) or not FView.HasDoc then
    Exit;
  FView.GotoProgress(ProgressTrack.Position / ProgressScale);
end;

{ Minor 8: auto turning waits while the track is pressed or dragged: SyncProgress would move the
  thumb under the pointer. }
procedure TMainForm.ProgressTrackMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    FView.PauseAutoTurn(apDrag);
end;

procedure TMainForm.ProgressTrackMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    FView.ResumeAutoTurn(apDrag);
  FocusView;   // the keys page the book, not the track
end;

{ A drag whose release went to another window (the track lost the mouse) ends here, at the next
  tick of the clock: nothing holds the track or the thumb any more. }
procedure TMainForm.EndLostDrag;
begin
  if (GetCaptureControl <> ProgressTrack) and not ReadScroll.Dragging then
    FView.ResumeAutoTurn(apDrag);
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
  if FView = nil then
    Exit;
  // Minor 8: auto turning waits while the thumb is dragged; the bar ends every press with
  // scEndScroll, a drag that lost the mouse too
  if ScrollCode = scTrack then
    FView.PauseAutoTurn(apDrag)
  else if ScrollCode = scEndScroll then
    FView.ResumeAutoTurn(apDrag);
  if not FView.HasDoc then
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

procedure TMainForm.ShowNotice(const AText: string);
begin
  if (AText = '') or ((FDismissed <> '') and (Pos(AText, FDismissed) > 0)) then
    Exit;
  if not NoticeBar.Visible or (NoticeBar.Message = '') then
    NoticeBar.Message := AText
  else if Pos(AText, NoticeBar.Message) = 0 then
    NoticeBar.Message := NoticeBar.Message + ' ' + AText;
  NoticeBar.Hint := NoticeBar.Message;   // the strip cuts a long text short
  NoticeBar.Visible := True;
end;

{ The user closed the strip: what it said is not said again until a save works. }
procedure TMainForm.NoticeBarClose(Sender: TObject; var AllowClose: Boolean);
begin
  FDismissed := NoticeBar.Message;
end;

procedure TMainForm.ShowStatus(const AText: string);
begin
  SetStatusText(AText);
  StatusTimer.Enabled := False;   // the five seconds start again
  StatusTimer.Enabled := True;
end;

procedure TMainForm.StatusTimerTimer(Sender: TObject);
begin
  ShowIdleStatus;
end;

procedure TMainForm.SetStatusText(const AText: string);
begin
  StatusLabel.Caption := AText;
  StatusLabel.Hint := AText;
end;

{ What the status line says when nothing else is to be said: the chapter the view is in,
  the book, or how many books the library has. }
function TMainForm.IdleStatusText: string;
begin
  if not FSession.IsOpen then
    Result := Format(rsLibraryCount, [FLibrary.Count])
  else if (FChapter >= 0) and (FChapter <= High(FSession.Toc)) then
    Result := UTF8Encode(FSession.Toc[FChapter].Title)
  else
    Result := FSession.Book.Title;
end;

{ The idle text now; a message still showing is cut short. }
procedure TMainForm.ShowIdleStatus;
begin
  StatusTimer.Enabled := False;
  SetStatusText(IdleStatusText);
end;

{ The idle text changed: shown, unless a message is showing, which brings it back itself. }
procedure TMainForm.RefreshIdleStatus;
begin
  if not StatusTimer.Enabled then
    SetStatusText(IdleStatusText);
end;

{ What the reads and saves of the library found out since the last call, as notices: a file
  from a newer build (said once a run), a file found damaged and set aside, saves skipped
  SkippedSavesToSay times in a row (said once for each run of skips). }
procedure TMainForm.ReportLibraryState;
begin
  if FLibrary.NewerFormat and not FNewerReported then
  begin
    FNewerReported := True;
    ShowNotice(rsLibraryNewer);
  end;
  if FLibrary.SetAsideCount > FSetAsideSeen then
  begin
    FSetAsideSeen := FLibrary.SetAsideCount;
    ShowNotice(rsLibrarySetAside);
  end;
  // the count only climbs by one or drops to 0: below the mark, a save wrote since it was said
  if FLibrary.SkippedSaves < SkippedSavesToSay then
    FSkipsReported := False
  else if not FSkipsReported then
  begin
    FSkipsReported := True;
    ShowNotice(rsLibrarySaveSkipped);
  end;
end;

{ WriteSettings, with a failure as a notice. }
procedure TMainForm.StoreSettings;
begin
  ShowNotice(WriteSettings);
end;

procedure TMainForm.ShowReadingPage(AReading: Boolean; ARefresh: Boolean);
var
  C: TCommand;
begin
  if not AReading and ARefresh then
    RefreshRecentList;
  if not AReading then
    FView.StopAutoTurn;   // SetDoc(nil) has done it already; the recent page never turns
  RecentTitle.Visible := not AReading;
  RecentList.Visible := not AReading;
  FView.Visible := AReading;
  UpdateScrollBar(AReading);
  ProgressTrack.Enabled := AReading;
  actCloseBook.Enabled := AReading;
  actToggleSidebar.Enabled := AReading;
  actAddBookmark.Enabled := AReading;
  actJump.Enabled := AReading;
  actFind.Enabled := AReading;
  actTocRules.Enabled := AReading;
  actFindNext.Enabled := AReading;
  actFindPrev.Enabled := AReading;
  actAutoTurn.Enabled := AReading;
  actSaveAs.Enabled := AReading;
  actSpeak.Enabled := AReading;
  for C := Low(TCommand) to High(TCommand) do
    if C in ReadingCommands then
      ActionOf(C).Enabled := AReading;
  ViewSelectionChanged(FView);
  UpdateAutoTurnButton;   // a new document stopped auto turning
  UpdateSpeechButton;     // and the reading aloud
  if not AReading then
    FindBar.Visible := False;
  UpdateSidebar;
  RefreshEncodingMenu;
  SyncProgress;
  if not AReading then
    GiveKeysTo(RecentList);
end;

{ The scroll bar beside the page, as ScrollBarMode says: 'hidden' none; 'always' shown; 'auto'
  shown and fading out while idle, keeping its width, so nothing moves when it goes. Never
  without a book (AReading). }
procedure TMainForm.UpdateScrollBar(AReading: Boolean);
begin
  if FSettings.ScrollBarMode = 'always' then
    ReadScroll.AutoHide := sbahNever
  else
    ReadScroll.AutoHide := sbahAuto;
  ReadScroll.Visible := AReading and (FSettings.ScrollBarMode <> 'hidden');
end;

{ The sidebar and its splitter show while a book is open and the setting says so; the
  recent-books page has the whole width. The sidebar has its width from the settings, or less
  where the reading column would keep less than MinColumnWidth beside it, but not less than
  SidebarMinWidth: a window too narrow for that hides it, its setting untouched. In full screen
  it is hidden and comes over the page from the left edge (EdgeTick). }
procedure TMainForm.UpdateSidebar;
var
  Shown: Boolean;
  Room, NewWidth: Integer;
begin
  actToggleSidebar.Checked := FSettings.SidebarVisible;
  if FFullScreen then
  begin
    if not FSession.IsOpen then
      HideOverlay(eoLeft);   // the book over the page closed
    Exit;
  end;
  Room := SidebarRoom;
  Shown := FSession.IsOpen and FSettings.SidebarVisible and (Room >= SidebarMinWidth);
  NewWidth := Scale96ToFont(Max(SidebarMinWidth, Min(FSettings.SidebarWidth, Room)));
  if (SidePanel.Visible = Shown) and (SideSplitter.Visible = Shown)
    and (not Shown or (SidePanel.Width = NewWidth)) then
    Exit;
  DisableAlign;
  try
    SidePanel.Width := NewWidth;
    SidePanel.Visible := Shown;
    // both are aligned left in the order of their Left: the splitter must come after the panel
    SideSplitter.Left := SidePanel.Left + SidePanel.Width;
    SideSplitter.Visible := Shown;
  finally
    EnableAlign;
  end;
end;

{ One list at a time under the tabs: 0 the chapters, 1 the bookmarks, 2 the search results. }
procedure TMainForm.SelectSideList(AIndex: Integer);
begin
  TocList.Visible := AIndex = 0;
  BookmarkList.Visible := AIndex = 1;
  SearchList.Visible := AIndex = 2;
end;

procedure TMainForm.ShowSideTab(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= SidebarTabCount) then
    Exit;
  SideTabs.TabIndex := AIndex;   // OnChange stores it, unless it is the search results
  SelectSideList(AIndex);
  // in full screen the sidebar is the one the left edge brings, its setting the window's out of
  // full screen; over the page it could cover the hit a search went to
  if FFullScreen or FSettings.SidebarVisible then
    Exit;
  FSettings.SidebarVisible := True;
  UpdateSidebar;
  StoreSettings;
end;

{ In full screen: the sidebar over the page, as the left edge brings it, its setting -- the
  window's out of full screen -- left alone; brought by the key, it stays until the pointer has
  been on it (EdgeTick). }
procedure TMainForm.actToggleSidebarExecute(Sender: TObject);
begin
  if FFullScreen then
  begin
    if SidePanel.Visible then
    begin
      HideOverlay(eoLeft);
      // the pointer may be at the left edge, which would bring it straight back
      Include(FEdgeWaits, eoLeft);
    end
    else if OverlayAllowed(eoLeft) then
    begin
      ShowOverlay(eoLeft);
      Include(FOverlayHeld, eoLeft);
      Exclude(FEdgeWaits, eoLeft);
    end;
    Exit;
  end;
  FSettings.SidebarVisible := not FSettings.SidebarVisible;
  UpdateSidebar;
  if not FSettings.SidebarVisible then
    FocusView;   // the keys may have been in the sidebar
  StoreSettings;
end;

{ The chapters or the bookmarks chosen are kept for the next run; the search results are not:
  that run has none, and opens on the tab chosen before them. }
procedure TMainForm.SideTabsChange(Sender: TObject);
var
  Tab: Integer;
begin
  if FSession = nil then
    Exit;   // the form file is still being read
  Tab := SideTabs.TabIndex;
  SelectSideList(Tab);
  if (Tab < 0) or (Tab >= SidebarTabCount) or (Tab = SearchTab)
    or (Tab = FSettings.SidebarTab) then
    Exit;
  FSettings.SidebarTab := Tab;
  StoreSettings;
end;

{ The width is kept in logical px, so it means the same on a screen of another scale. A drag
  stops where the reading column would keep less than MinColumnWidth. }
procedure TMainForm.SideSplitterMoved(Sender: TObject);
var
  W: Integer;
begin
  W := EnsureRange(ScaleFontTo96(SidePanel.Width), SidebarMinWidth,
    Max(SidebarMinWidth, Min(SidebarMaxWidth, SidebarRoom)));
  if SidePanel.Width <> Scale96ToFont(W) then
    SidePanel.Width := Scale96ToFont(W);   // a drag past the limit stays at the limit
  if W = FSettings.SidebarWidth then
    Exit;
  FSettings.SidebarWidth := W;
  StoreSettings;
end;

{ The widest the sidebar can be now, logical px: what the window leaves beside the splitter,
  the scroll bar and MinColumnWidth of reading column. }
function TMainForm.SidebarRoom: Integer;
var
  Avail: Integer;
begin
  Avail := ClientWidth - SideSplitter.Width;
  if ReadScroll.Visible then
    Dec(Avail, ReadScroll.Width);
  Result := ScaleFontTo96(Avail) - MinColumnWidth;
end;

{ The chapters of the open book, a hint when it has none, and a last row when there are more
  than the list holds. }
procedure TMainForm.FillTocList;
var
  Toc: TTocEntries;
  I: Integer;
begin
  Toc := FSession.Toc;
  TocList.Items.BeginUpdate;
  try
    TocList.Items.Clear;
    if FSession.IsOpen then
    begin
      for I := 0 to High(Toc) do
        TocList.Items.Add(UTF8Encode(Toc[I].Title));
      if Length(Toc) = 0 then
        TocList.Items.Add(rsTocEmpty)
      else if FSession.TocTruncated then
        TocList.Items.Add(rsTocTruncated);
    end;
  finally
    TocList.Items.EndUpdate;
  end;
  FChapter := -2;   // new rows: select the chapter again
  UpdateChapter;
end;

{ The chapter the view is in, after every move: the list follows it unless the user is
  moving through the list, and the status line names it. }
procedure TMainForm.UpdateChapter;
var
  Index: Integer;
begin
  if FView.HasDoc then
    Index := TocIndexAt(FSession.Toc, FView.PageStart)
  else
    Index := -1;
  if Index = FChapter then
    Exit;
  FChapter := Index;
  if not TocList.Focused then
    TocList.ItemIndex := Index;
  RefreshIdleStatus;
end;

{ A row of the chapters list that is a chapter: the view goes there and takes the keys. The
  hint rows go nowhere. }
procedure TMainForm.GoToChapter(AIndex: Integer);
begin
  if not FView.HasDoc or (AIndex < 0) or (AIndex > High(FSession.Toc)) then
    Exit;
  FView.GotoPos(FSession.Toc[AIndex].Position);
  FocusView;
end;

procedure TMainForm.TocListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FullScreenEscape(Key, Shift) or (Key <> VK_RETURN) or (Shift <> []) then
    Exit;   // the arrows only move the selection
  GoToChapter(TocList.ItemIndex);
  Key := 0;
end;

{ The row of AList a mouse button released at (X, Y) clicked: the list selects a row on the left
  press, so a left release on the selected row is a click on it. -1 for any other release: of
  another button, on another row, or below the rows. The sidebar lists go to that row. }
function ClickedRow(AList: TTyListBox; AButton: TMouseButton; X, Y: Integer): Integer;
begin
  Result := -1;
  if AButton <> mbLeft then
    Exit;
  Result := AList.ItemAtPos(Point(X, Y), True);
  if Result <> AList.ItemIndex then
    Result := -1;
end;

procedure TMainForm.TocListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  GoToChapter(ClickedRow(TocList, Button, X, Y));   // -1 goes nowhere
end;

{ The bookmarks of the open book, in position order (as the session gives them), or a hint row
  when there are none. }
procedure TMainForm.FillBookmarkList;
var
  I: Integer;
begin
  FMarks := nil;
  if FSession.IsOpen then
    FMarks := FSession.Bookmarks;
  BookmarkList.Items.BeginUpdate;
  try
    BookmarkList.Items.Clear;
    if FSession.IsOpen then
    begin
      for I := 0 to High(FMarks) do
        BookmarkList.Items.Add(BookmarkRowText(FMarks[I]));
      if Length(FMarks) = 0 then
        BookmarkList.Items.Add(BookmarksEmptyText);
    end;
  finally
    BookmarkList.Items.EndUpdate;
  end;
  BookmarkList.ItemIndex := -1;
end;

{ A bookmark's row, in the sidebar and in the page menu: its words and how far into the book. }
function TMainForm.BookmarkRowText(const AMark: TBookmark): string;
begin
  if AMark.TextLength > 0 then
    Result := Format(rsBookmarkRow, [BookmarkLabel(BookmarkWords(AMark)),
      PercentText(AMark.Position / AMark.TextLength)])
  else
    Result := Format(rsBookmarkRow, [BookmarkLabel(BookmarkWords(AMark)), PercentText(0)]);
end;

procedure TMainForm.SelectBookmark(AIndex: Integer);
begin
  if Length(FMarks) = 0 then
    BookmarkList.ItemIndex := -1
  else
    BookmarkList.ItemIndex := EnsureRange(AIndex, 0, High(FMarks));
end;

function TMainForm.AddBookmarkHere: Boolean;
var
  Id: string;
  I, Row: Integer;
begin
  Result := False;
  if not FView.HasDoc then
    Exit;
  try
    Id := FSession.AddBookmark(FView.PageStart, Now);
  except
    on E: Exception do
    begin
      ShowNotice(Format(rsSaveFailed, [E.Message]));
      Exit;
    end;
  end;
  if Id = '' then
  begin
    ShowStatus(rsBookmarkExists);
    Exit;
  end;
  Result := True;
  SaveNow;   // a failure is a notice; the bookmark stays in this run's library
  FillBookmarkList;
  Row := -1;
  for I := 0 to High(FMarks) do
    if FMarks[I].Id = Id then
      Row := I;
  SelectBookmark(Row);
  if FSettings.SidebarVisible then
    ShowSideTab(1);
  ShowStatus(rsBookmarkAdded);
end;

function TMainForm.RenameBookmarkAt(AIndex: Integer; const AName: string): Boolean;
begin
  Result := False;
  if not FSession.IsOpen or (AIndex < 0) or (AIndex > High(FMarks)) then
    Exit;
  try
    Result := FSession.RenameBookmark(FMarks[AIndex].Id, AName);
  except
    on E: Exception do
      ShowNotice(Format(rsSaveFailed, [E.Message]));
  end;
  if Result then
    SaveNow;
  RefillBookmarks(AIndex);
end;

{ The list again after a rename or a delete, done or not: one that failed found the bookmark
  removed by another copy, whose row goes now; other copies' changes show too. ARow is selected,
  or the last row when there are fewer. }
procedure TMainForm.RefillBookmarks(ARow: Integer);
begin
  FillBookmarkList;
  SelectBookmark(ARow);
end;

function TMainForm.DeleteBookmarkAt(AIndex: Integer): Boolean;
begin
  Result := False;
  if not FSession.IsOpen or (AIndex < 0) or (AIndex > High(FMarks)) then
    Exit;
  try
    Result := FSession.RemoveBookmark(FMarks[AIndex].Id);
  except
    on E: Exception do
      ShowNotice(Format(rsSaveFailed, [E.Message]));
  end;
  if Result then
    SaveNow;
  RefillBookmarks(AIndex);
end;

procedure TMainForm.GoToBookmarkAt(AIndex: Integer);
begin
  if not FView.HasDoc or (AIndex < 0) or (AIndex > High(FMarks)) then
    Exit;
  FView.GotoPos(FMarks[AIndex].Position);
  FocusView;
end;

function TMainForm.JumpTo(const AInput: string): Boolean;
var
  Target: Integer;
begin
  Result := False;
  if not FView.HasDoc then
    Exit;
  if not ParseJumpTarget(AInput, FSession.Doc.Length, Target) then
  begin
    ShowStatus(rsJumpInvalid);
    Exit;
  end;
  FView.GotoPos(Target);
  Result := True;
end;

procedure TMainForm.RenameBookmarkQuery(AIndex: Integer);
var
  Value: string;
  Asked: Boolean;
begin
  if (AIndex < 0) or (AIndex > High(FMarks)) then
    Exit;
  Value := FMarks[AIndex].Name;
  BeginDialog;
  try
    Asked := AskText(rsRenameBookmarkTitle, rsRenameBookmarkPrompt, Value);
  finally
    EndDialog;
  end;
  if Asked then
    RenameBookmarkAt(AIndex, Trim(Value));
end;

procedure TMainForm.actAddBookmarkExecute(Sender: TObject);
begin
  AddBookmarkHere;
end;

procedure TMainForm.actJumpExecute(Sender: TObject);
var
  Value: string;
  Asked: Boolean;
begin
  Value := '';
  BeginDialog;
  try
    Asked := AskText(rsJumpTitle, rsJumpPrompt, Value);
  finally
    EndDialog;
  end;
  if Asked and JumpTo(Value) then
    FocusView;
end;

procedure TMainForm.BookmarkListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FullScreenEscape(Key, Shift) or (Shift <> []) then
    Exit;
  case Key of
    VK_RETURN: GoToBookmarkAt(BookmarkList.ItemIndex);
    VK_F2: RenameBookmarkQuery(BookmarkList.ItemIndex);
    VK_DELETE: DeleteBookmarkAt(BookmarkList.ItemIndex);
  else
    Exit;   // the arrows only move the selection
  end;
  Key := 0;
end;

{ A right press selects the row under the pointer (the list does that for the left button
  only), or none over empty space, so the menu acts on what the user pointed at. }
procedure TMainForm.BookmarkListMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbRight then
    BookmarkList.ItemIndex := BookmarkList.ItemAtPos(Point(X, Y), True);
end;

procedure TMainForm.BookmarkListMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  GoToBookmarkAt(ClickedRow(BookmarkList, Button, X, Y));   // -1 goes nowhere
end;

procedure TMainForm.MenuBookmarkGoClick(Sender: TObject);
begin
  GoToBookmarkAt(BookmarkList.ItemIndex);
end;

procedure TMainForm.MenuBookmarkRenameClick(Sender: TObject);
begin
  RenameBookmarkQuery(BookmarkList.ItemIndex);
end;

procedure TMainForm.MenuBookmarkDeleteClick(Sender: TObject);
begin
  DeleteBookmarkAt(BookmarkList.ItemIndex);
end;

{ No hits, rows, highlight or count: the document changed, or a search failed. }
procedure TMainForm.ClearSearch;
begin
  FHits := nil;
  FHitsTruncated := False;
  FCurrentHit := -1;
  FSearched := False;
  SearchList.Items.Clear;
  FindCountLabel.Caption := '';
  FView.SetHighlight(0, 0);
end;

{ A row per hit, up to MaxListedHits, each an excerpt starting a little before the hit; a last
  row saying how many are left out. }
procedure TMainForm.FillSearchList;
var
  I: Integer;
begin
  SearchList.Items.BeginUpdate;
  try
    SearchList.Items.Clear;
    for I := 0 to Min(Length(FHits), MaxListedHits) - 1 do
      SearchList.Items.Add(UTF8Encode(#$2026 +
        FSession.Doc.Excerpt(Max(0, FHits[I].Position - 10), 40)));
    if Length(FHits) > MaxListedHits then
      SearchList.Items.Add(Format(rsSearchMoreHits, [Length(FHits) - MaxListedHits]));
  finally
    SearchList.Items.EndUpdate;
  end;
  SearchList.ItemIndex := -1;
end;

{ The current hit is marked in the view while the bar shows, and only then. }
procedure TMainForm.ShowCurrentHit;
begin
  if FindBar.Visible and (FCurrentHit >= 0) and (FCurrentHit <= High(FHits)) then
    FView.SetHighlight(FHits[FCurrentHit].Position, FHits[FCurrentHit].Length)
  else
    FView.SetHighlight(0, 0);
end;

{ The view goes to hit AIndex and marks it; the bar shows where it is among the hits, the list
  selects its row. AWrapped: the search went round the end of the book to get there. }
procedure TMainForm.GoToHit(AIndex: Integer; AWrapped: Boolean; ABackward: Boolean);
var
  Count: string;
begin
  if not FView.HasDoc or (AIndex < 0) or (AIndex > High(FHits)) then
    Exit;
  FCurrentHit := AIndex;
  FindBar.Visible := True;
  FView.GotoPos(FHits[AIndex].Position);
  ShowCurrentHit;
  Count := Format('%d / %d', [AIndex + 1, Length(FHits)]);
  if FHitsTruncated then
    Count := Count + '+';
  FindCountLabel.Caption := Count;
  if AIndex < Min(SearchList.Count, MaxListedHits) then
    SearchList.ItemIndex := AIndex
  else
    SearchList.ItemIndex := -1;
  if AWrapped and ABackward then
    ShowStatus(rsSearchWrappedToEnd)
  else if AWrapped then
    ShowStatus(rsSearchWrapped);
end;

function TMainForm.RunSearch(const AQuery: string; ARegex: Boolean): Boolean;
var
  Hits: TSearchHits;
  Truncated, Found: Boolean;
  Error: string;
  OldCursor: TCursor;
  From, Index: Integer;
begin
  Result := False;
  ClearSearch;
  if not FView.HasDoc or (AQuery = '') then
    Exit;
  // a regex with (?i) takes TRegExpr's slow path: seconds on a book of several megabytes
  OldCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    Found := FindHits(UTF8Decode(AQuery), ARegex, Hits, Truncated, Error);
  finally
    Screen.Cursor := OldCursor;
  end;
  if not Found then
  begin
    ShowStatus(Format(rsSearchBadPattern, [Error]));
    Exit;
  end;
  Result := True;
  FSearched := True;
  FSearchedQuery := AQuery;
  FSearchedRegex := ARegex;
  FHits := Hits;
  FHitsTruncated := Truncated;
  if Length(FHits) = 0 then
  begin
    FindCountLabel.Caption := rsSearchNoHits;
    Exit;
  end;
  FillSearchList;
  ShowSideTab(SearchTab);
  From := FView.Position - 1;   // a hit right at the place is the first
  Index := NextHit(FHits, From);
  GoToHit(Index, FHits[Index].Position <= From);
end;

function TMainForm.FindHits(const AQuery: UnicodeString; ARegex: Boolean;
  out AHits: TSearchHits; out ATruncated: Boolean; out AError: string): Boolean;
begin
  Result := FindAll(FSession.Doc.Text, AQuery, ARegex, AHits, ATruncated, AError);
end;

procedure TMainForm.FindNext;
var
  From, Index: Integer;
begin
  if not FView.HasDoc or (Length(FHits) = 0) then
    Exit;
  From := FView.Position;
  Index := NextHit(FHits, From);
  GoToHit(Index, FHits[Index].Position <= From);
end;

procedure TMainForm.FindPrev;
var
  From, Index: Integer;
begin
  if not FView.HasDoc or (Length(FHits) = 0) then
    Exit;
  From := FView.Position;
  Index := PrevHit(FHits, From);
  GoToHit(Index, FHits[Index].Position >= From, True);
end;

procedure TMainForm.CloseFindBar;
begin
  FindBar.Visible := False;
  ShowCurrentHit;
  FocusView;
end;

{ The bar with its box focused and the box's text selected, to be typed over or searched again. }
procedure TMainForm.ShowFindBar;
begin
  if not FView.HasDoc then
    Exit;
  FindBar.Visible := True;
  ShowCurrentHit;
  if FindBox.CanSetFocus then
    FindBox.SetFocus;
  FindBox.SelectAll;
end;

{ The box's query or the regex toggle differ from what the hits were found with. }
function TMainForm.SearchChanged: Boolean;
begin
  Result := not FSearched or (FindBox.Text <> FSearchedQuery)
    or (RegexButton.Down <> FSearchedRegex);
end;

procedure TMainForm.actFindExecute(Sender: TObject);
begin
  ShowFindBar;
end;

{ F3: the next hit; with nothing found yet, the bar to search with. }
procedure TMainForm.actFindNextExecute(Sender: TObject);
begin
  if FindBar.Visible and SearchChanged and (FindBox.Text <> '') then
    RunSearch(FindBox.Text, RegexButton.Down)
  else if Length(FHits) = 0 then
    ShowFindBar
  else
    FindNext;
end;

procedure TMainForm.actFindPrevExecute(Sender: TObject);
begin
  if FindBar.Visible and SearchChanged and (FindBox.Text <> '') then
    RunSearch(FindBox.Text, RegexButton.Down)
  else if Length(FHits) = 0 then
    ShowFindBar
  else
    FindPrev;
end;

{ Enter or the box's search button: a new query or toggle is searched for, the same one goes
  on to the next hit. }
procedure TMainForm.FindBoxInvokeSearch(Sender: TObject);
begin
  if SearchChanged then
    RunSearch(FindBox.Text, RegexButton.Down)
  else
    FindNext;
end;

{ Esc closes the bar; Shift+Enter goes back (a changed query is searched for first). Plain
  Enter is the box's own: it invokes the search. }
procedure TMainForm.FindBoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
    CloseFindBar
  else if (Key = VK_RETURN) and (Shift = [ssShift]) then
  begin
    if SearchChanged then
      RunSearch(FindBox.Text, RegexButton.Down)
    else
      FindPrev;
  end
  else
    Exit;
  Key := 0;
end;

procedure TMainForm.FindCloseButtonClick(Sender: TObject);
begin
  CloseFindBar;
end;

{ A row of the search list that is a hit: the view goes there and takes the keys. The last
  row saying more were found goes nowhere. }
procedure TMainForm.GoToSearchRow(ARow: Integer);
begin
  if (ARow < 0) or (ARow >= Min(Length(FHits), MaxListedHits)) then
    Exit;
  GoToHit(ARow, False);
  FocusView;
end;

procedure TMainForm.SearchListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FullScreenEscape(Key, Shift) or (Key <> VK_RETURN) or (Shift <> []) then
    Exit;   // the arrows only move the selection
  GoToSearchRow(SearchList.ItemIndex);
  Key := 0;
end;

procedure TMainForm.SearchListMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  GoToSearchRow(ClickedRow(SearchList, Button, X, Y));   // -1 goes nowhere
end;

procedure TMainForm.AccrueReading(AActive: Boolean; ANow: TDateTime);
begin
  if (FRestSeconds > 0)
    and (Round((ANow - FRestCounted) * MSecsPerDay) >= RestIdleSeconds * 1000) then
    FRestSeconds := 0;
  if not FSession.IsOpen then
    Exit;
  // listening is reading, in the background, minimized and in the tray too
  if ReadingAloud or (AActive and (WindowState <> wsMinimized) and (FView.AutoTurning
    or ((FLastActivity > 0)
    and (Round((ANow - FLastActivity) * MSecsPerDay) <= ReadingIdleSeconds * 1000)))) then
  begin
    FSession.AddReadingTime(1);
    CountRestSecond(ANow);
  end;
  UpdateReadTime;   // another copy's time comes in with a save, too
end;

{ A second of reading time towards the rest reminder, while it is on; at RestHours hours the
  notice, and the count starts again. }
procedure TMainForm.CountRestSecond(ANow: TDateTime);
begin
  if not FSettings.RestReminder then
    Exit;
  Inc(FRestSeconds);
  FRestCounted := ANow;
  if FRestSeconds < FSettings.RestHours * 3600 then
    Exit;
  FRestSeconds := 0;
  ShowNotice(Format(rsRestReminder, [FSettings.RestHours]));
end;

procedure TMainForm.UpdateReadTime;
begin
  if FSession.IsOpen then
    ReadTimeLabel.Caption := ReadTimeText(FSession.ReadSeconds)
  else
    ReadTimeLabel.Caption := '';
end;

function TMainForm.FileStateIndex(const APath: string): Integer;
begin
  for Result := 0 to High(FFileStates) do
    if SameFileName(FFileStates[Result].Path, APath) then
      Exit;
  Result := -1;
end;

procedure TMainForm.NoteFileState(const APath: string; AExists: Boolean);
var
  I: Integer;
begin
  I := FileStateIndex(APath);
  if I < 0 then
  begin
    I := Length(FFileStates);
    SetLength(FFileStates, I + 1);
    FFileStates[I].Path := APath;
  end;
  FFileStates[I].Exists := AExists;
end;

function TMainForm.BookFileMissing(const APath: string; AProbe: Boolean): Boolean;
var
  I: Integer;
begin
  I := FileStateIndex(APath);
  if (I < 0) and AProbe then
  begin
    NoteFileState(APath, FileExists(APath));
    I := High(FFileStates);
  end;
  Result := (I >= 0) and not FFileStates[I].Exists;
end;

procedure TMainForm.RefreshRecentList(AProbe: Boolean);
var
  I, Percent: Integer;
  Rec: TBookRecord;
  Row, Day: string;
  Selected: Integer;
begin
  // another copy may have moved a book on; an unreadable file leaves memory as it is
  try
    FLibrary.Reload;
  except
    on Exception do ;
  end;
  ReportLibraryState;   // the read may have found the file damaged and set it aside
  Inc(FRecentRefreshes);
  Selected := RecentList.ItemIndex;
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
      if BookFileMissing(Rec.Path, AProbe) then
        Row := Row + rsRecentFileMissing;
      RecentList.Items.Add(Row);
    end;
    if Length(FRecent) = 0 then
      RecentList.Items.Add(RecentEmptyText);
  finally
    RecentList.Items.EndUpdate;
  end;
  if Length(FRecent) > 0 then
    RecentList.ItemIndex := EnsureRange(Selected, 0, High(FRecent))
  else
    RecentList.ItemIndex := -1;
end;

procedure TMainForm.RefreshEncodingMenu;
var
  I: Integer;
  Current: TBookEncoding;
begin
  // a format that fixes its encoding (UMD, EPUB) leaves the whole menu off
  EncodingMenu.Enabled := FSession.CanChangeEncoding;
  if not FSession.IsOpen then
    Exit;
  Current := NameToEncoding(FSession.Book.Encoding);
  for I := 0 to EncodingMenu.Count - 1 do
    EncodingMenu.Items[I].Checked := EncodingMenu.Items[I].Tag = Ord(Current);
end;

procedure TMainForm.UpdateModeButton;
begin
  if FSettings.ThemeMode = 'dark' then
    ModeButton.GlyphName := 'sun'
  else
    ModeButton.GlyphName := 'moon';
  actToggleMode.Hint := ShortcutHint(cmToggleMode);
end;

{ Play while the pages stand still, pause while they turn. }
procedure TMainForm.UpdateAutoTurnButton;
begin
  if FView.AutoTurning then
    AutoTurnButton.GlyphName := 'pause'
  else
    AutoTurnButton.GlyphName := 'play';
  actAutoTurn.Hint := ShortcutHint(cmAutoTurn);
end;

procedure TMainForm.UpdateClock;
begin
  ClockLabel.Caption := FormatDateTime('hh:nn', Now);
end;

{ Gives AControl the keys: at once when it can take the focus; while the window is not shown
  yet (at start-up), as the control the window focuses when it shows, which would otherwise be
  its first tab stop (the chapter list when the sidebar shows). }
procedure TMainForm.GiveKeysTo(AControl: TWinControl);
begin
  if AControl.CanSetFocus then
    AControl.SetFocus
  else if not Visible then
    ActiveControl := AControl;
end;

procedure TMainForm.FocusView;
begin
  GiveKeysTo(FView);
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
  if not Confirm(Format(rsRemoveBookConfirm, [Rec.Title, Length(FLibrary.Bookmarks(Rec))])) then
    Exit;
  if FSession.Book = Rec then
    CloseBook;
  FRecent := nil;   // Remove frees the record
  FLibrary.Remove(Rec);
  RefreshRecentList;
  if RecentList.ItemIndex >= 0 then
    RecentList.ItemIndex := Min(AIndex, RecentList.Count - 1);
  try
    FLibrary.Save;
  except
    on E: Exception do
      ShowNotice(Format(rsSaveFailed, [E.Message]));
  end;
  ReportLibraryState;
  ShowIdleStatus;
end;

function TMainForm.Confirm(const AText: string): Boolean;
begin
  BeginDialog;
  try
    if Assigned(FOnConfirm) then
      Result := FOnConfirm(AText)
    else
      // "No" is the default: Del followed by Enter must not remove the book
      Result := TyMessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes;
  finally
    EndDialog;
  end;
end;

procedure TMainForm.RecentListDblClick(Sender: TObject);
begin
  OpenRecent(RecentList.ItemIndex);
end;

procedure TMainForm.RecentListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FullScreenEscape(Key, Shift) or (Shift <> []) then
    Exit;
  case Key of
    VK_RETURN: OpenRecent(RecentList.ItemIndex);
    VK_DELETE: RemoveRecent(RecentList.ItemIndex);
  else
    Exit;
  end;
  Key := 0;
end;

{ A right press selects the row under the pointer (the list does that for the left button
  only), or none over empty space, so the menu acts on what the user pointed at. }
procedure TMainForm.RecentListMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbRight then
    RecentList.ItemIndex := RecentList.ItemAtPos(Point(X, Y), True);
end;

procedure TMainForm.MenuRecentOpenClick(Sender: TObject);
begin
  OpenRecent(RecentList.ItemIndex);
end;

procedure TMainForm.MenuRecentRemoveClick(Sender: TObject);
begin
  RemoveRecent(RecentList.ItemIndex);
end;

procedure TMainForm.ViewMenuPopup(Sender: TObject);
begin
  RefreshEncodingMenu;
  FillRecentMenu;
  FillBookmarkMenu;
  MenuFindSelection.Visible := FView.HasSelection;
  MenuSpeakHere.Visible := actSpeak.Visible and FView.HasDoc;
end;

{ Where 从这里朗读 begins: the text marked, else the character pointed at, else (the menu key) the
  page. }
procedure TMainForm.MenuPlaceAt(Sender: TObject; const P: TPoint);
begin
  FMenuPlace := -1;
  if (Sender = FView) and FView.HasSelection then
    FMenuPlace := FView.SelectionStart
  else if (Sender = FView) and (P.X <> -1) then
    FMenuPlace := FView.PositionAt(P.X, P.Y);
end;

{ The page and the recent page pop the page menu up themselves (it is no control's PopupMenu),
  where the pointer is, or at the control's corner for the keyboard's menu key, as LCL does. }
procedure TMainForm.PageContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  P: TPoint;
begin
  Handled := True;
  P := MousePos;
  MenuPlaceAt(Sender, P);
  if P.X = -1 then
    P := Point(0, 0);
  P := (Sender as TControl).ClientToScreen(P);
  ViewMenu.PopupComponent := TComponent(Sender);
  ViewMenu.PopUp(P.X, P.Y);
end;

{ 最近阅读: the library's MaxMenuBooks latest books, latest first; the placeholder (none) alone
  when it has none. The rows of the last pop-up go first. }
procedure TMainForm.FillRecentMenu;
var
  Books: TBookRecords;
  Item: TMenuItem;
  I: Integer;
begin
  for I := MenuRecentBooks.Count - 1 downto 0 do
    if MenuRecentBooks.Items[I] <> MenuRecentNone then
      MenuRecentBooks.Items[I].Free;
  Books := FLibrary.Recent(MaxMenuBooks);
  SetLength(FMenuBooks, Length(Books));
  for I := 0 to High(Books) do
  begin
    FMenuBooks[I] := Books[I].Path;
    Item := TMenuItem.Create(ViewMenu);
    Item.Caption := MenuCaption(Books[I].Title);
    Item.Tag := I;
    Item.OnClick := @RecentMenuItemClick;
    MenuRecentBooks.Insert(I, Item);
  end;
  MenuRecentNone.Visible := Length(Books) = 0;
end;

{ 书签: add and the line, then the open book's first MaxMenuBookmarks bookmarks in position order,
  as the sidebar shows them; nothing to choose without a book. }
procedure TMainForm.FillBookmarkMenu;
var
  Marks: TBookmarks;
  Item: TMenuItem;
  I, N: Integer;
begin
  while MenuBookmarks.Count > MenuBookmarkLine.MenuIndex + 1 do
    MenuBookmarks.Items[MenuBookmarks.Count - 1].Free;
  MenuBookmarks.Enabled := FSession.IsOpen;
  Marks := nil;
  if FSession.IsOpen then
    Marks := FSession.Bookmarks;
  N := Min(Length(Marks), MaxMenuBookmarks);
  SetLength(FMenuMarks, N);
  for I := 0 to N - 1 do
  begin
    FMenuMarks[I] := Marks[I].Position;
    Item := TMenuItem.Create(ViewMenu);
    Item.Caption := MenuCaption(BookmarkRowText(Marks[I]));
    Item.Tag := I;
    Item.OnClick := @BookmarkMenuItemClick;
    MenuBookmarks.Add(Item);
  end;
end;

{ The open book's row leaves it as it is; another opens its book. }
procedure TMainForm.RecentMenuItemClick(Sender: TObject);
var
  I: Integer;
begin
  I := (Sender as TMenuItem).Tag;
  if (I < 0) or (I > High(FMenuBooks)) then
    Exit;
  if FSession.IsOpen and SameFileName(FMenuBooks[I], FSession.Book.Path) then
    FocusView
  else
    OpenBookFile(FMenuBooks[I]);
end;

procedure TMainForm.BookmarkMenuItemClick(Sender: TObject);
var
  I: Integer;
begin
  I := (Sender as TMenuItem).Tag;
  if not FView.HasDoc or (I < 0) or (I > High(FMenuMarks)) then
    Exit;
  FView.GotoPos(FMenuMarks[I]);
  FocusView;
end;

procedure TMainForm.EncodingClick(Sender: TObject);
var
  Error: TSessionError;
  Place: Integer;
begin
  if not FSession.CanChangeEncoding then
    Exit;
  StopSpeech;   // the reader lets go of the document, as the view does
  // the session frees the current document on success: the view lets go of it first
  Place := FView.Position;
  FView.SetDoc(nil, 0);
  if FSession.ChangeEncoding(TBookEncoding((Sender as TMenuItem).Tag), Error) then
  begin
    FView.SetDoc(FSession.Doc, FSession.StartPos);
    ClearSearch;   // the hits were in the old text
    FillTocList;   // the session built the chapters of the new text
    FillBookmarkList;
  end
  else
  begin
    FView.SetDoc(FSession.Doc, Place);
    ShowCurrentHit;
    ShowStatus(SessionErrorText(Error, FSession.Book.Path));
  end;
  RefreshEncodingMenu;
  UpdateAutoTurnButton;   // a new document stopped auto turning
end;

procedure TMainForm.actOpenExecute(Sender: TObject);
var
  Chosen: string;
  Asked: Boolean;
begin
  BeginDialog;
  try
    Asked := ChooseOpenFile(Chosen);
  finally
    EndDialog;
  end;
  if Asked then
    OpenBookFile(Chosen);
end;

function TMainForm.ChooseOpenFile(out AFileName: string): Boolean;
begin
  Result := OpenDlg.Execute;
  if Result then
    AFileName := OpenDlg.FileName
  else
    AFileName := '';
end;

function TMainForm.RunModal(ADialog: TCustomForm): Integer;
begin
  Result := ADialog.ShowModal;
end;

function TMainForm.AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
begin
  Result := TyInputQuery(ATitle, APrompt, AValue);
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
    RunModal(Dialog);
  finally
    Dialog.Free;
  end;
end;

procedure TMainForm.actTocRulesExecute(Sender: TObject);
var
  Dialog: TTocRulesForm;
  Answer: Integer;
begin
  if not FSession.IsOpen then
    Exit;
  Dialog := CreateTocRulesDialog;
  try
    BeginDialog;
    try
      Answer := RunModal(Dialog);
    finally
      EndDialog;
    end;
    if Answer = mrOk then
      ApplyTocPattern(Dialog.Pattern);
  finally
    Dialog.Free;
  end;
end;

function TMainForm.CreateTocRulesDialog: TTocRulesForm;
begin
  Result := TTocRulesForm.Create(Self);
  Result.LoadFrom(FSession.Doc, UTF8Decode(FSession.Book.TocPattern), FSession.Conversion);
end;

function TMainForm.ApplyTocPattern(const APattern: UnicodeString): Boolean;
var
  Error: string;
begin
  Result := False;
  if not FSession.IsOpen then
    Exit;
  if not FSession.SetTocPattern(APattern, Error) then
  begin
    ShowStatus(Format(rsSearchBadPattern, [Error]));
    Exit;
  end;
  Result := True;
  SaveNow;   // a failure is a notice; the rule stays in this run's library
  FillTocList;
  ShowStatus(Format(rsTocUpdated, [Length(FSession.Toc)]));
end;

function TMainForm.CreateSettingsDialog: TSettingsForm;
begin
  Result := TSettingsForm.Create(Self);
  EnsureSpeechEngine;   // its voices and the speech page; none once exiting
  // the voices first: LoadFrom chooses the stored one among them
  if (FSpeechEngine <> nil) and FSpeechEngine.Available then
    Result.LoadVoices(True, FSpeechEngine.Voices)
  else
    Result.LoadVoices(False, []);
  Result.LoadFrom(FSettings);
  Result.LoadBossKeySupport(FHotKey.Supported);
  Result.OnSettingsChanged := @SettingsDialogChanged;
  Result.OnSaveSettings := @SettingsDialogSave;
  Result.OnConfirm := @Confirm;   // the shortcuts page asks as the main form does
  Result.OnSpeakSample := @SettingsDialogSample;
end;

{ Every change in the dialog is applied as it is made; the file is written when the dialog
  asks (SettingsDialogSave), once the changes stop or it closes. }
procedure TMainForm.SettingsDialogChanged(Sender: TObject; const ASettings: TReaderSettings);
begin
  ApplyLook(ASettings);
end;

procedure TMainForm.SettingsDialogSave(Sender: TObject);
begin
  StoreSettings;
end;

{ A real exit, also with CloseToTray (FormClose). With a dialog open -- the tray menu can be
  reached then -- the window and its dialog come to the front instead: the dialog is closed
  first. }
procedure TMainForm.actExitExecute(Sender: TObject);
begin
  if ModalOpen then
  begin
    RestoreWindow;
    Exit;
  end;
  FExiting := True;
  Close;
end;

{ Stores the place and the library; a failure is a notice, a save that wrote lets the notice the
  user closed come back should it be needed again -- one skipped (another copy's lock, a file
  that cannot be read now) does not. }
function TMainForm.SaveNow: Boolean;
begin
  Result := False;
  try
    FSession.Flush;
    Result := True;
    if FLibrary.SkippedSaves = 0 then
      FDismissed := '';
  except
    on E: Exception do
      ShowNotice(Format(rsSaveFailed, [E.Message]));
  end;
end;

procedure TMainForm.SaveTimerTimer(Sender: TObject);
begin
  SaveNow;
  ReportLibraryState;
end;

procedure TMainForm.ClockTimerTimer(Sender: TObject);
begin
  UpdateClock;
  EndLostDrag;
  AccrueReading(Application.Active, Now);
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
      // also the restored bounds: a window that starts maximized has had no normal state for
      // LCL to note them from (StoreWindowPlacement reads them)
      SetRestoredBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
    end;
  end;
  if FSettings.WindowMaximized then
    WindowState := wsMaximized;
end;

{ The normal bounds -- the ones it has in the normal state, else the restored bounds LCL notes
  of every normal state (none yet: the ones stored last time stay) -- and whether it is
  maximized, or was when full screen began. Full screen itself is never kept; minimized, the
  maximized flag stays as stored. }
procedure TMainForm.StoreWindowPlacement;
var
  R: TRect;
begin
  if not FFullScreen and (WindowState = wsNormal) then
    R := BoundsRect
  else
    R := Bounds(RestoredLeft, RestoredTop, RestoredWidth, RestoredHeight);
  if (R.Right > R.Left) and (R.Bottom > R.Top) then
  begin
    FSettings.WindowLeft := R.Left;
    FSettings.WindowTop := R.Top;
    FSettings.WindowWidth := R.Right - R.Left;
    FSettings.WindowHeight := R.Bottom - R.Top;
  end;
  if FFullScreen then
    FSettings.WindowMaximized := FPreFullScreenMaximized
  else
    case WindowState of
      wsNormal: FSettings.WindowMaximized := False;
      wsMaximized: FSettings.WindowMaximized := True;
    end;
end;

function TMainForm.PersistState: string;
var
  Wait: Integer;
begin
  StoreWindowPlacement;
  Result := WriteSettings;
  if FCloseWaited then
    Wait := 0
  else
    Wait := FCloseWaitMs;
  FCloseWaited := True;
  StopSpeech;   // the document goes
  if FSession.IsOpen then
    FView.SetDoc(nil, 0);
  try
    if FSession.IsOpen then
      FSession.Close(Wait)
    else
      FLibrary.Save(Wait);   // what an earlier save skipped (a book closed or removed from the list)
  except
    on E: Exception do
      Result := Format(rsSaveFailed, [E.Message]);
  end;
end;

{ --- commands and their shortcuts --- }

function TMainForm.ActionOf(ACommand: TCommand): TAction;
begin
  Result := nil;
  case ACommand of
    cmOpen: Result := actOpen;
    cmCloseBook: Result := actCloseBook;
    cmToggleSidebar: Result := actToggleSidebar;
    cmToggleMode: Result := actToggleMode;
    cmSettings: Result := actSettings;
    cmAddBookmark: Result := actAddBookmark;
    cmJump: Result := actJump;
    cmFind: Result := actFind;
    cmFindNext: Result := actFindNext;
    cmFindPrev: Result := actFindPrev;
    cmTocRules: Result := actTocRules;
    cmFullScreen: Result := actFullScreen;
    cmAutoTurn: Result := actAutoTurn;
    cmSaveAs: Result := actSaveAs;
    tyreader.commands.cmExit: Result := actExit;   // a form has a CMExit of its own
    cmSpeak: Result := actSpeak;
    cmConvertNone: Result := actConvertNone;
    cmConvertSimplified: Result := actConvertSimplified;
    cmConvertTraditional: Result := actConvertTraditional;
    cmAbout: Result := actAbout;
    cmCopy: Result := actCopy;
    cmSelectAll: Result := actSelectAll;
    cmNextLine: Result := actNextLine;
    cmPrevLine: Result := actPrevLine;
    cmNextPage: Result := actNextPage;
    cmPrevPage: Result := actPrevPage;
    cmNextParagraph: Result := actNextParagraph;
    cmGotoStart: Result := actGotoStart;
    cmGotoEnd: Result := actGotoEnd;
  end;
end;

{ Every key goes to one command: the first, in TCommand order, that lists it and may have it
  (EffectiveShortcuts). A settings file edited by hand can give a key to two commands, list it
  twice for one, or give a global command a key that types; the shortcuts page shows the keys
  the same way and does not let that happen. }
procedure TMainForm.ApplyShortcuts;
var
  C: TCommand;
  I: Integer;
  Act: TAction;
begin
  FKeys := EffectiveShortcuts(FSettings.Shortcuts);
  for C := Low(TCommand) to High(TCommand) do
  begin
    // a key the focused control leaves in its KeyDown goes to the action that has it, before
    // the control can type it: on an action, a reading command's Space would never reach the
    // find box
    Act := ActionOf(C);
    Act.SecondaryShortCuts.Clear;
    if (C in ReadingCommands) or (Length(FKeys[C]) = 0) then
      Act.ShortCut := 0
    else
    begin
      Act.ShortCut := FKeys[C][0];
      for I := 1 to High(FKeys[C]) do
        Act.SecondaryShortCuts.AddObject(ShortcutToText(FKeys[C][I]),
          TObject(PtrUInt(FKeys[C][I])));
    end;
  end;
  UpdateHints;
  ShowReadingKeysInMenu(ViewMenu.Items);
  // the rows of the empty lists say how to fill them
  if (Length(FRecent) = 0) and (RecentList.Count = 1) then
    RecentList.Items[0] := RecentEmptyText;
  if FSession.IsOpen and (Length(FMarks) = 0) and (BookmarkList.Count = 1) then
    BookmarkList.Items[0] := BookmarksEmptyText;
end;

{ A reading command's row in the page menu shows the command's first key in effect, as a global
  command's row shows its action's. Its action has no ShortCut, and the page menu is no control's
  PopupMenu (PageContextPopup), so the key on the row only shows: it acts on the page alone
  (ViewKeyDown). }
procedure TMainForm.ShowReadingKeysInMenu(AItem: TMenuItem);
var
  I: Integer;
  C: TCommand;
  Child: TMenuItem;
begin
  for I := 0 to AItem.Count - 1 do
  begin
    Child := AItem.Items[I];
    for C := Low(TCommand) to High(TCommand) do
      if (C in ReadingCommands) and (Child.Action = ActionOf(C)) then
        if Length(FKeys[C]) > 0 then
          Child.ShortCut := FKeys[C][0]
        else
          Child.ShortCut := 0;
    ShowReadingKeysInMenu(Child);
  end;
end;

{ The first shortcut of ACommand in effect, as text; '' when it has none. }
function TMainForm.KeyText(ACommand: TCommand): string;
begin
  Result := '';
  if Length(FKeys[ACommand]) > 0 then
    Result := ShortcutToText(FKeys[ACommand][0]);
end;

{ The words of ACommand's hint, without the shortcut: what its button does now. }
function TMainForm.HintName(ACommand: TCommand): string;
begin
  case ACommand of
    cmOpen: Result := rsHintOpen;
    cmToggleSidebar: Result := rsHintSidebar;
    cmSettings: Result := rsHintSettings;
    cmAddBookmark: Result := rsHintAddBookmark;
    cmFind: Result := rsHintFind;
    cmFindNext: Result := rsHintFindNext;
    cmFindPrev: Result := rsHintFindPrev;
    cmToggleMode:
      if FSettings.ThemeMode = 'dark' then
        Result := rsHintLightMode
      else
        Result := rsHintDarkMode;
    cmAutoTurn:
      if (FView <> nil) and FView.AutoTurning then
        Result := rsHintAutoTurnStop
      else
        Result := rsHintAutoTurnStart;
    cmFullScreen:
      if FFullScreen then
        Result := rsHintLeaveFullScreen
      else
        Result := rsHintFullScreen;
    cmSpeak:
      if ReadingAloud then
        Result := rsHintSpeakStop
      else
        Result := rsHintSpeakStart;
  else
    Result := CommandName(ACommand);
  end;
end;

function TMainForm.ShortcutHint(ACommand: TCommand): string;
var
  Key: string;
begin
  Result := HintName(ACommand);
  Key := KeyText(ACommand);
  if Key <> '' then
    Result := Format(rsHintWithShortcut, [Result, Key]);
end;

{ An action's hint is its controls' hint. }
procedure TMainForm.UpdateHints;
var
  C: TCommand;
begin
  for C := Low(TCommand) to High(TCommand) do
    ActionOf(C).Hint := ShortcutHint(C);
end;

{ The formats of the books the reader opens, as a sentence names them: 'TXT、UMD、EPUB', from
  the registered importers. }
function BookFormatNames: string;
var
  Exts: TStringArray;
  I: Integer;
begin
  Result := '';
  Exts := BookExtensions;
  for I := 0 to High(Exts) do
    if I = 0 then
      Result := UpperCase(Copy(Exts[I], 2, MaxInt))
    else
      Result := Format(rsListJoin, [Result, UpperCase(Copy(Exts[I], 2, MaxInt))]);
end;

function TMainForm.RecentEmptyText: string;
begin
  if KeyText(cmOpen) <> '' then
    Result := Format(rsRecentEmpty, [BookFormatNames, KeyText(cmOpen)])
  else
    Result := Format(rsRecentEmptyNoKey, [BookFormatNames]);
end;

function TMainForm.BookmarksEmptyText: string;
begin
  if KeyText(cmAddBookmark) <> '' then
    Result := Format(rsBookmarksEmpty, [KeyText(cmAddBookmark)])
  else
    Result := rsBookmarksEmptyNoKey;
end;

{ --- auto turning --- }

procedure TMainForm.actAutoTurnExecute(Sender: TObject);
begin
  if FView.AutoTurning then
    FView.StopAutoTurn
  else
  begin
    StopSpeech;   // the two never run together
    FView.StartAutoTurn;   // nothing at the end of the book
  end;
  UpdateAutoTurnButton;
end;

{ It reached the end of the book. }
procedure TMainForm.ViewAutoTurnStopped(Sender: TObject);
begin
  UpdateAutoTurnButton;
  ShowStatus(rsAutoTurnEnded);
end;

procedure TMainForm.WindowStateChanged(AState: TWindowState);
begin
  if FView = nil then
    Exit;   // the form file is still being read
  if AState = wsMinimized then
    FView.PauseAutoTurn(apMinimized)
  else
    FView.ResumeAutoTurn(apMinimized);
  // the window left full screen by itself -- the restore button of the title bar over the page,
  // a double-click on it -- or went into it: the bars follow. Minimized it stays full screen.
  if FFullScreen and (AState in [wsNormal, wsMaximized]) then
    LeaveFullScreenLayout
  else if not FFullScreen and (AState = wsFullScreen) then
  begin
    FPreFullScreenMaximized := False;   // not known: the window went there without SetFullScreen
    EnterFullScreenLayout;
  end;
end;

procedure TMainForm.FormWindowStateChange(Sender: TObject);
begin
  WindowStateChanged(WindowState);
end;

{ --- reading aloud --- }

function TMainForm.CreateSpeechEngine: TSpeechEngine;
begin
  Result := CreatePlatformSpeech;
end;

procedure TMainForm.EnsureSpeechEngine;
begin
  if (FSpeechEngine <> nil) or FExiting then
    Exit;
  FSpeechEngine := CreateSpeechEngine;
  FSpeech := TSpeechReader.Create(FSpeechEngine);
  FSpeech.OnProgress := @SpeechProgress;
  FSpeech.OnFinished := @SpeechFinished;
  FSpeech.OnFailed := @SpeechFailed;
  // no engine on this platform: no speech command anywhere (its button, the menus)
  actSpeak.Visible := FSpeechEngine.Available;
  ApplySpeechSettings;
end;

function TMainForm.ReadingAloud: Boolean;
begin
  Result := (FSpeech <> nil) and FSpeech.Active;
end;

procedure TMainForm.actSpeakExecute(Sender: TObject);
begin
  if ReadingAloud then
    StopSpeech
  else
    StartSpeech;
end;

{ From APos, or from the first character of the page (-1); auto turning stops. Nothing without a
  book or an engine (the command is hidden then, but its key may still reach it). }
procedure TMainForm.StartSpeech(APos: Integer);
begin
  if FView.HasDoc then
    EnsureSpeechEngine;   // F8 before the queued engine came
  if (FSpeech = nil) or not FView.HasDoc or not FSpeechEngine.Available then
    Exit;
  if FView.AutoTurning then
  begin
    FView.StopAutoTurn;
    UpdateAutoTurnButton;
  end;
  SpeechTimer.Enabled := True;   // before Start: with nothing left to read it finishes inside
  FSpeechRestart := False;
  if APos < 0 then
    APos := FView.PageStart;
  FSpeech.Start(FSession.Doc, APos);
  UpdateSpeechButton;
end;

{ Also what the settings dialog's sample is still saying. The engine is asked only when there is
  something to stop. }
procedure TMainForm.StopSpeech;
begin
  if FSpeech = nil then
    Exit;
  SpeechTimer.Enabled := False;
  FSpeechRestart := False;
  if FSpeech.Active or FSpeechEngine.Speaking then
    FSpeech.Stop;
  UpdateSpeechButton;
end;

{ The button stays down and the command checked while the book is read aloud. }
procedure TMainForm.UpdateSpeechButton;
var
  Reading: Boolean;
begin
  Reading := ReadingAloud;
  SpeakButton.Down := Reading;
  actSpeak.Checked := Reading;
  actSpeak.Hint := ShortcutHint(cmSpeak);
end;

{ The reading goes on, or, after the user moved the page (FSpeechRestart), starts again from
  the page's first character: that tick is the restart, as F8 would be. A burst of moves within
  a tick restarts once. }
procedure TMainForm.SpeechTimerTimer(Sender: TObject);
begin
  // an engine that pumps messages while it is asked may let this timer in again
  if (FSpeech = nil) or FInSpeechTimer then
    Exit;
  FInSpeechTimer := True;
  try
    if FSpeechRestart then
    begin
      FSpeechRestart := False;
      if FSpeech.Active and FView.HasDoc then
      begin
        FSpeech.Start(FSession.Doc, FView.PageStart);
        Exit;
      end;
    end;
    FSpeech.Tick;
  finally
    FInSpeechTimer := False;
  end;
end;

{ The voice, rate and volume of the settings, given to the engine when they change. }
procedure TMainForm.ApplySpeechSettings;
begin
  if FSpeechEngine = nil then
    Exit;
  if not FSpeechSet or (FSpeechVoice <> FSettings.SpeechVoice) then
    FSpeechEngine.SetVoice(FSettings.SpeechVoice);
  if not FSpeechSet or (FSpeechRate <> FSettings.SpeechRate) then
    FSpeechEngine.SetRate(FSettings.SpeechRate);
  if not FSpeechSet or (FSpeechVolume <> FSettings.SpeechVolume) then
    FSpeechEngine.SetVolume(FSettings.SpeechVolume);
  FSpeechSet := True;
  FSpeechVoice := FSettings.SpeechVoice;
  FSpeechRate := FSettings.SpeechRate;
  FSpeechVolume := FSettings.SpeechVolume;
end;

{ A chunk starts: the page goes to it when it does not start on the page, between the page's
  first character and the end of its last whole line. }
procedure TMainForm.SpeechProgress(Sender: TObject; APos: Integer);
begin
  if (APos >= FView.PageStart) and (APos < FView.PageEnd) then
    Exit;
  FSpeechMoving := True;
  try
    FView.GotoPos(APos);
  finally
    FSpeechMoving := False;
  end;
end;

procedure TMainForm.SpeechFinished(Sender: TObject);
begin
  SpeechTimer.Enabled := False;
  UpdateSpeechButton;
  ShowStatus(rsSpeechEnded);
end;

{ The engine said nothing for three chunks in a row. }
procedure TMainForm.SpeechFailed(Sender: TObject);
begin
  SpeechTimer.Enabled := False;
  UpdateSpeechButton;
  ShowStatus(rsSpeechFailed);
end;

{ The settings dialog's 试听: one sentence at the voice, rate and volume in effect, which the
  dialog has applied already; the book's reading stops for it. }
procedure TMainForm.SettingsDialogSample(Sender: TObject);
begin
  if (FSpeechEngine = nil) or not FSpeechEngine.Available then
    Exit;
  StopSpeech;
  FSpeechEngine.Speak(UTF8Decode(rsSpeechSample));
end;

{ --- the tray, the boss key and the close --- }

function TMainForm.CreateGlobalHotKey(AOnFire: TNotifyEvent): TGlobalHotKey;
begin
  Result := TGlobalHotKey.Create(AOnFire);
end;

procedure TMainForm.SetWindowShown(AShown: Boolean);
begin
  if not AShown then
  begin
    Hide;
    Exit;
  end;
  Show;
  if WindowState = wsMinimized then
    Application.Restore;
  // the window, or a dialog of it, in front of the program the user was in
  Application.BringToFront;
end;

procedure TMainForm.SetTrayIconShown(AShown: Boolean);
begin
  TrayIcon.Visible := AShown;
end;

function TMainForm.ModalOpen: Boolean;
begin
  Result := Screen.GetCurrentModalForm <> nil;
end;

procedure TMainForm.UpdateTrayIcon;
var
  Want: Boolean;
begin
  Want := not FExiting and (FSettings.ShowTrayIcon or FWindowHidden or
    (FSettings.BossKeyEnabled and (FHotKey <> nil) and FHotKey.Supported));
  if Want = FTrayShown then
    Exit;
  FTrayShown := Want;
  SetTrayIconShown(Want);
end;

{ The tray icon's hint: the open book's title, as the window's caption has it. }
procedure TMainForm.UpdateTrayHint;
begin
  if FSession.IsOpen then
    TrayIcon.Hint := FSession.Book.Title
  else
    TrayIcon.Hint := rsAppTitle;
end;

{ The global key the settings ask for: registered while the boss key is on where the platform
  has global keys, once for each key asked for. The key held before is let go of first; a key
  another program holds is said once and not tried again until the setting changes. A key one of
  the commands has in effect is not registered -- the global key would take it from the command
  -- and is said once (a settings file edited by hand, or a command given the key later; the
  settings dialog refuses it as the boss key). Nothing once exiting (a settings dialog closed by
  the end of the program applies its settings after the exit let go of the key). }
procedure TMainForm.ApplyBossKey;
var
  Want, Clash: Word;
  Holder: TCommand;
begin
  if FExiting then
    Exit;
  Want := 0;
  Clash := 0;
  Holder := Low(TCommand);
  if FSettings.BossKeyEnabled and FHotKey.Supported and BossKeyAllowed(FSettings.BossKey) then
    if FindShortcutOwner(FKeys, FSettings.BossKey, Holder) then
      Clash := FSettings.BossKey
    else
      Want := FSettings.BossKey;
  if (Clash <> 0) and (Clash <> FBossKeyClash) then
    ShowNotice(Format(rsBossKeyUsedByCommand, [ShortcutToText(Clash), CommandName(Holder)]));
  FBossKeyClash := Clash;
  if Want = FBossKeyTried then
    Exit;
  FBossKeyTried := Want;
  FHotKey.Unregister;
  if (Want <> 0) and not FHotKey.Register(Want) then
    ShowNotice(Format(rsBossKeyTaken, [ShortcutToText(Want)]));
end;

procedure TMainForm.BossKeyFired(Sender: TObject);
begin
  BossKeyPressed;
end;

procedure TMainForm.BossKeyPressed;
begin
  if FExiting or ModalOpen then
    Exit;
  if FWindowHidden then
  begin
    RestoreWindow;
    Exit;
  end;
  if FView.AutoTurning then
  begin
    FView.StopAutoTurn;
    UpdateAutoTurnButton;
  end;
  StopSpeech;
  HideWindow;
end;

{ M14: nothing is closed and the page stays as it is; the reading aloud goes on, auto turning
  stops, and the place is saved at once (SaveTimer goes on saving it). }
procedure TMainForm.PutInTray;
begin
  if FView.AutoTurning then
  begin
    FView.StopAutoTurn;
    UpdateAutoTurnButton;
  end;
  if FSession.IsOpen then
  begin
    SaveNow;   // a failure is a notice, there when the window comes back
    ReportLibraryState;
  end;
  HideWindow;
end;

procedure TMainForm.HideWindow;
begin
  FWindowHidden := True;
  EdgeTimer.Enabled := False;   // no bars to bring over a page nobody sees
  SetWindowShown(False);
  UpdateTrayIcon;
end;

procedure TMainForm.RestoreWindow;
begin
  if FExiting then
    Exit;
  FWindowHidden := False;
  SetWindowShown(True);
  if FFullScreen then
    EdgeTimer.Enabled := True;
  UpdateTrayIcon;
end;

{ The start of a real exit, before the save that may wait: auto turning, the reading aloud and
  every timer stop, the boss key is let go of, the window and the tray icon go. }
procedure TMainForm.StopForExit;
begin
  FView.StopAutoTurn;
  StopSpeech;
  SaveTimer.Enabled := False;
  ClockTimer.Enabled := False;
  EdgeTimer.Enabled := False;
  StatusTimer.Enabled := False;
  SpeechTimer.Enabled := False;
  FHotKey.Unregister;
  FBossKeyTried := 0;
  if not FWindowHidden then
    HideWindow
  else
    UpdateTrayIcon;
end;

procedure TMainForm.SessionEnding(Sender: TObject);
begin
  if FExiting then
    Exit;
  FCloseWaitMs := Min(FCloseWaitMs, SessionEndWaitMs);
  FExiting := True;
  Close;
end;

{ --- about --- }

procedure TMainForm.actAboutExecute(Sender: TObject);
var
  License: string;
begin
  AboutDialog.Version := AppVersion;
  AboutDialog.Description := rsAboutDescription;
  License := ResourceLicenseText;
  if License = '' then
    License := LicenseText(ExtractFilePath(ParamStr(0)) + LicenseResource);
  AboutDialog.LicenseText := License;
  if AboutDialog.AppIcon.Graphic = nil then
    if not Application.Icon.Empty then
      AboutDialog.AppIcon.Assign(Application.Icon);
  BeginDialog;
  try
    ExecuteAboutDialog;
  finally
    EndDialog;
  end;
end;

{ Minor 8: auto turning waits while a modal window of the page is open -- the
  jump and rename questions, the TOC rules, a confirmation, the file dialogs, About -- not the
  settings dialog, whose changes show on the page as they are made. They may nest (a question
  from a dialog). }
procedure TMainForm.BeginDialog;
begin
  Inc(FDialogs);
  FView.PauseAutoTurn(apDialog);
end;

procedure TMainForm.EndDialog;
begin
  if FDialogs > 0 then
    Dec(FDialogs);
  if FDialogs = 0 then
    FView.ResumeAutoTurn(apDialog);
end;

procedure TMainForm.ExecuteAboutDialog;
begin
  AboutDialog.Execute;
end;

procedure TMainForm.TrayIconClick(Sender: TObject);
begin
  RestoreWindow;
end;

procedure TMainForm.MenuTrayShowClick(Sender: TObject);
begin
  RestoreWindow;
end;

{ --- simplified / traditional --- }

{ The open book shown in AMode, at the same place: the session rebuilds its document and
  chapters (positions unchanged) and frees the old document, which the view and the reader let
  go of first. The hits were in the old text; the chapter list is filled again, the bookmarks'
  rows follow the text. With no book only the session's mode changes. }
procedure TMainForm.ApplyConversion(AMode: THanConversion);
var
  Place: Integer;
begin
  if AMode <> FSession.Conversion then
  begin
    if not FSession.IsOpen then
      FSession.SetConversion(AMode)
    else
    begin
      StopSpeech;
      Place := FView.Position;
      FView.SetDoc(nil, 0);
      try
        FSession.SetConversion(AMode);
      finally
        FView.SetDoc(FSession.Doc, Place);
      end;
      ClearSearch;
      FillTocList;
      FillBookmarkList;
      UpdateAutoTurnButton;   // a new document stopped auto turning
    end;
  end;
  UpdateConversionActions;
end;

{ The three commands are one choice: the one in effect is checked. }
procedure TMainForm.UpdateConversionActions;
begin
  actConvertNone.Checked := FSession.Conversion = hcNone;
  actConvertSimplified.Checked := FSession.Conversion = hcSimplified;
  actConvertTraditional.Checked := FSession.Conversion = hcTraditional;
end;

{ A setting, kept across books: applied at once and saved. }
procedure TMainForm.ChooseConversion(AMode: THanConversion);
var
  S: TReaderSettings;
begin
  S := FSettings;
  S.HanConversion := HanConversionKey(AMode);
  ApplySettings(S);
end;

procedure TMainForm.actConvertNoneExecute(Sender: TObject);
begin
  ChooseConversion(hcNone);
end;

procedure TMainForm.actConvertSimplifiedExecute(Sender: TObject);
begin
  ChooseConversion(hcSimplified);
end;

procedure TMainForm.actConvertTraditionalExecute(Sender: TObject);
begin
  ChooseConversion(hcTraditional);
end;

{ What a bookmark's row says: its name; else the text at its place as the book shows it now --
  the text there when it is the excerpt stored, in whatever conversion that was stored (they are
  compared as simplified, as RelocatePosition compares them), else the stored excerpt in the
  conversion in use. }
function TMainForm.BookmarkWords(const AMark: TBookmark): UnicodeString;
var
  Stored, Here: UnicodeString;
begin
  if AMark.Name <> '' then
    Exit(UTF8Decode(AMark.Name));
  Stored := UTF8Decode(AMark.Excerpt);
  Here := Copy(FSession.Doc.Excerpt(AMark.Position, BookmarkExcerptChars), 1, Length(Stored));
  if (Stored <> '') and (ConvertHan(Here, hcSimplified) = ConvertHan(Stored, hcSimplified)) then
    Result := Here
  else
    Result := ConvertHan(Stored, FSession.Conversion);
end;

{ --- the reading commands: their keys act on the page only (ViewKeyDown) --- }

procedure TMainForm.actNextLineExecute(Sender: TObject);
begin
  FView.NextLine;
end;

procedure TMainForm.actPrevLineExecute(Sender: TObject);
begin
  FView.PrevLine;
end;

procedure TMainForm.actNextPageExecute(Sender: TObject);
begin
  FView.NextPage;
end;

procedure TMainForm.actPrevPageExecute(Sender: TObject);
begin
  FView.PrevPage;
end;

procedure TMainForm.actNextParagraphExecute(Sender: TObject);
begin
  FView.NextParagraph;
end;

procedure TMainForm.actGotoStartExecute(Sender: TObject);
begin
  FView.GotoStart;
end;

procedure TMainForm.actGotoEndExecute(Sender: TObject);
begin
  FView.GotoEnd;
end;

{ --- full screen: the bars over the page, the pointer --- }

procedure TMainForm.actFullScreenExecute(Sender: TObject);
begin
  SetFullScreen(not FFullScreen);
end;

procedure TMainForm.EdgeTimerTimer(Sender: TObject);
begin
  EdgeTick(ScreenToClient(Mouse.CursorPos), Now);
end;

procedure TMainForm.SetFullScreen(AOn: Boolean);
begin
  if AOn = FFullScreen then
    Exit;
  DisableAlign;   // the page is laid out once, at the window's new size
  try
    if AOn then
    begin
      FPreFullScreenMaximized := WindowState = wsMaximized;
      EnterFullScreenLayout;
      WindowState := wsFullScreen;
    end
    else
    begin
      LeaveFullScreenLayout;
      // TTyForm brings back the bounds from before full screen
      if FPreFullScreenMaximized then
        WindowState := wsMaximized
      else
        WindowState := wsNormal;
    end;
  finally
    EnableAlign;
  end;
end;

{ The bars hidden and out of the layout (alNone: shown over the page later, they take nothing
  from it), the edges watched. }
procedure TMainForm.EnterFullScreenLayout;
var
  O: TEdgeOverlay;
  Refocus: Boolean;
begin
  FFullScreen := True;
  Refocus := (ActiveControl <> nil) and (WindowBar.ContainsControl(ActiveControl)
    or BottomBar.ContainsControl(ActiveControl) or SidePanel.ContainsControl(ActiveControl));
  DisableAlign;
  try
    WindowBar.Visible := False;
    WindowBar.Align := alNone;
    BottomBar.Visible := False;
    BottomBar.Align := alNone;
    SidePanel.Visible := False;
    SidePanel.Align := alNone;
    SideSplitter.Visible := False;
  finally
    EnableAlign;
  end;
  for O := Low(TEdgeOverlay) to High(TEdgeOverlay) do
    FOverlaySeen[O] := 0;
  FOverlayHeld := [];
  FEdgeWaits := [];
  FLastCursor := Point(Low(Integer), Low(Integer));   // the first tick counts as a move
  FCursorMoved := 0;
  EdgeTimer.Enabled := True;
  if Refocus then
    FocusPage;
  UpdateFullScreenButton;
end;

{ The bars back in the layout as they were -- the title bar above the notice strip, the sidebar
  before its splitter -- and shown, the sidebar as its setting says; the pointer shown. }
procedure TMainForm.LeaveFullScreenLayout;
var
  Refocus: Boolean;
begin
  FFullScreen := False;
  EdgeTimer.Enabled := False;
  ShowPointer;
  Refocus := (ActiveControl <> nil) and SidePanel.ContainsControl(ActiveControl);
  DisableAlign;
  try
    // aligned in the order of their places (TWinControl.AlignControls), not by the order the
    // bars were last brought over the page in
    SidePanel.Align := alLeft;
    SidePanel.Left := 0;
    WindowBar.Align := alTop;
    WindowBar.Top := 0;
    NoticeBar.Top := WindowBar.Height;
    WindowBar.Visible := True;
    BottomBar.Align := alBottom;
    BottomBar.Top := ClientHeight - BottomBar.Height;
    BottomBar.Visible := True;
    UpdateSidebar;   // shown or hidden, the splitter after it
  finally
    EnableAlign;
  end;
  if Refocus and not SidePanel.Visible then
    FocusPage;
  UpdateFullScreenButton;
end;

procedure TMainForm.UpdateFullScreenButton;
begin
  if FFullScreen then
    FullScreenButton.GlyphName := 'minimize'
  else
    FullScreenButton.GlyphName := 'maximize';
  actFullScreen.Hint := ShortcutHint(cmFullScreen);
end;

{ The keys go to the page: the book, or the recent list without one. }
procedure TMainForm.FocusPage;
begin
  if FView.HasDoc then
    FocusView
  else
    GiveKeysTo(RecentList);
end;

{ Esc on the page or on a bar over it: lets go of the text marked, else closes the find bar
  while it shows, else leaves full screen. False when it has nothing to do. }
function TMainForm.HandleEscape: Boolean;
begin
  Result := True;
  if FView.HasSelection then
    FView.ClearSelection
  else if FindBar.Visible then
    CloseFindBar
  else if FFullScreen then
    SetFullScreen(False)
  else
    Result := False;
end;

{ A list's key: in full screen the sidebar's lists are over the page and the recent list is the
  page, so Esc there is the page's (HandleEscape). True, the key taken, when it was. }
function TMainForm.FullScreenEscape(var Key: Word; Shift: TShiftState): Boolean;
begin
  Result := (Key = VK_ESCAPE) and (Shift = []) and FFullScreen and HandleEscape;
  if Result then
    Key := 0;
end;

function TMainForm.OverlayBar(AOverlay: TEdgeOverlay): TWinControl;
begin
  case AOverlay of
    eoTop: Result := WindowBar;
    eoBottom: Result := BottomBar;
  else
    Result := SidePanel;
  end;
end;

{ Where the bar goes over the page: along its edge of the form, the whole length of it. }
function TMainForm.OverlayBounds(AOverlay: TEdgeOverlay): TRect;
begin
  case AOverlay of
    eoTop: Result := Rect(0, 0, ClientWidth, WindowBar.Height);
    eoBottom: Result := Rect(0, ClientHeight - BottomBar.Height, ClientWidth, ClientHeight);
  else
    Result := Rect(0, 0, SidePanel.Width, ClientHeight);
  end;
end;

{ The sidebar only with a book open. }
function TMainForm.OverlayAllowed(AOverlay: TEdgeOverlay): Boolean;
begin
  Result := (AOverlay <> eoLeft) or FSession.IsOpen;
end;

{ P in the form, within EdgeZone of the bar's edge. }
function TMainForm.AtEdge(AOverlay: TEdgeOverlay; const P: TPoint): Boolean;
var
  Zone: Integer;
begin
  Result := PtInRect(Rect(0, 0, ClientWidth, ClientHeight), P);
  if not Result then
    Exit;
  Zone := Scale96ToFont(EdgeZone);
  case AOverlay of
    eoTop: Result := P.Y < Zone;
    eoBottom: Result := P.Y >= ClientHeight - Zone;
  else
    Result := P.X < Zone;
  end;
end;

{ P on the bar or within OverlayMargin of it; or a control on it has the mouse (a drag on the
  progress track that went off the bar) or the open popup menu (a bookmark's). }
function TMainForm.OnOverlay(AOverlay: TEdgeOverlay; const P: TPoint): Boolean;
var
  Bar: TWinControl;
  R: TRect;
begin
  Bar := OverlayBar(AOverlay);
  R := Bar.BoundsRect;
  InflateRect(R, Scale96ToFont(OverlayMargin), Scale96ToFont(OverlayMargin));
  Result := PtInRect(R, P) or Bar.ContainsControl(GetCaptureControl)
    or ((ActivePopupMenu <> nil) and (ActivePopupMenu.PopupComponent is TControl)
      and Bar.ContainsControl(TControl(ActivePopupMenu.PopupComponent)));
end;

procedure TMainForm.ShowOverlay(AOverlay: TEdgeOverlay);
var
  Bar: TWinControl;
begin
  Bar := OverlayBar(AOverlay);
  Bar.BoundsRect := OverlayBounds(AOverlay);
  Bar.Visible := True;
  Bar.BringToFront;   // over the page and whatever else is there
end;

{ A bar that goes with the keys on it gives them to the page. }
procedure TMainForm.HideOverlay(AOverlay: TEdgeOverlay);
var
  Bar: TWinControl;
  Refocus: Boolean;
begin
  Exclude(FOverlayHeld, AOverlay);
  Bar := OverlayBar(AOverlay);
  if not Bar.Visible then
    Exit;
  Refocus := (ActiveControl <> nil) and Bar.ContainsControl(ActiveControl);
  Bar.Visible := False;
  if Refocus then
    FocusPage;
end;

{ The bars over the page follow the window's size. }
procedure TMainForm.PlaceOverlays;
var
  O: TEdgeOverlay;
begin
  for O := Low(TEdgeOverlay) to High(TEdgeOverlay) do
    if OverlayBar(O).Visible then
      OverlayBar(O).BoundsRect := OverlayBounds(O);
end;

{ AControl's bounds in the form's client coordinates. }
function TMainForm.FormRect(AControl: TControl): TRect;
var
  C: TControl;
begin
  Result := Bounds(0, 0, AControl.Width, AControl.Height);
  C := AControl;
  while (C <> nil) and (C <> Self) do
  begin
    OffsetRect(Result, C.Left, C.Top);
    C := C.Parent;
  end;
end;

{ P on the book's page and on no bar over it. }
function TMainForm.PointerOverPage(const P: TPoint): Boolean;
var
  O: TEdgeOverlay;
begin
  Result := FView.Visible and PtInRect(FormRect(FView), P);
  if Result then
    for O := Low(TEdgeOverlay) to High(TEdgeOverlay) do
      if OverlayBar(O).Visible and PtInRect(OverlayBar(O).BoundsRect, P) then
        Exit(False);
end;

procedure TMainForm.ShowPointer;
begin
  if FView.Cursor <> crIBeam then
    FView.Cursor := crIBeam;
end;

procedure TMainForm.EdgeTick(const ACursor: TPoint; ANow: TDateTime);

  function MsSince(AThen: TDateTime): Int64;
  begin
    Result := Round((ANow - AThen) * MSecsPerDay);
  end;

var
  O: TEdgeOverlay;
begin
  // Minor 9: under a modal window the bars stay as they are: one taken away would take the list
  // the dialog came from, and the focus would go to a disabled window
  if not FFullScreen or ModalOpen then
    Exit;
  if (ACursor.X <> FLastCursor.X) or (ACursor.Y <> FLastCursor.Y) then
  begin
    FLastCursor := ACursor;
    FCursorMoved := ANow;
    ShowPointer;
  end;
  for O := Low(TEdgeOverlay) to High(TEdgeOverlay) do
    if not OverlayAllowed(O) then
      HideOverlay(O)
    else if AtEdge(O, ACursor) then
    begin
      if O in FEdgeWaits then
        Continue;   // its key took it away with the pointer here: it waits for the pointer to go
      if not OverlayBar(O).Visible then
        ShowOverlay(O);
      FOverlaySeen[O] := ANow;
      Exclude(FOverlayHeld, O);   // the pointer's from now on
    end
    else
    begin
      Exclude(FEdgeWaits, O);   // the pointer left the edge: it brings the bar again
      if not OverlayBar(O).Visible then
        Continue;
      if OnOverlay(O, ACursor) then
      begin
        FOverlaySeen[O] := ANow;
        Exclude(FOverlayHeld, O);
      end
      else if not (O in FOverlayHeld) and (MsSince(FOverlaySeen[O]) > OverlayLingerMs) then
        HideOverlay(O);
    end;
  if (FView.Cursor <> crNone) and (MsSince(FCursorMoved) >= PointerRestMs)
    and PointerOverPage(ACursor) then
    FView.Cursor := crNone;
end;

{ --- click to turn pages --- }

procedure TMainForm.ViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  PagePress(Button, Point(X, Y), Now);
  if ssShift in Shift then
    FClickArmed := False;   // it marks text up to here (the view's MouseDown)
end;

procedure TMainForm.ViewMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  PageRelease(Button, Point(X, Y), Now);
end;

function TMainForm.WasInFront: Boolean;
begin
  if Assigned(FOnInFront) then
    Result := FOnInFront()
  else
    Result := Application.Active;
end;

{ P within ClickSlop of where the page was pressed, either way. }
function TMainForm.NearPress(const P: TPoint): Boolean;
var
  Slop: Integer;
begin
  Slop := Scale96ToFont(ClickSlop);
  Result := (Abs(P.X - FClickFrom.X) <= Slop) and (Abs(P.Y - FClickFrom.Y) <= Slop);
end;

procedure TMainForm.PagePress(AButton: TMouseButton; const P: TPoint; ANow: TDateTime);
begin
  if AButton <> mbLeft then
    Exit;
  FClickFrom := P;
  FClickTime := ANow;
  // with text marked the click lets go of it, and that is all
  FClickArmed := FSettings.ClickToTurn and FView.HasDoc and not FView.HasSelection and WasInFront;
end;

procedure TMainForm.PageRelease(AButton: TMouseButton; const P: TPoint; ANow: TDateTime);
begin
  if (AButton <> mbLeft) or not FClickArmed then
    Exit;
  FClickArmed := False;
  if not NearPress(P) or (Round((ANow - FClickTime) * MSecsPerDay) > ClickMs)
    or not FSettings.ClickToTurn or not FView.HasDoc then
    Exit;
  FLastActivity := ANow;   // reading, even at an end of the book where the page stays
  if FClickFrom.X * 3 < FView.ClientWidth then
    FView.PrevPage
  else
    FView.NextPage;
end;

{ --- copy; save as UTF-8 --- }

procedure TMainForm.ViewSelectionChanged(Sender: TObject);
begin
  actCopy.Enabled := FView.HasSelection;
end;

{ A reading command (by default Ctrl+C on the page): the text marked, with the platform's line
  breaks. }
procedure TMainForm.actCopyExecute(Sender: TObject);
var
  Marked: UnicodeString;
begin
  Marked := FView.SelectedText;
  if Marked = '' then
    Exit;
  CopyText(UTF8Encode(WithLineEndings(Marked)));
  ShowStatus(Format(rsCopied, [Length(UnicodeStringReplace(Marked, #10, '', [rfReplaceAll]))]));
end;

procedure TMainForm.actSelectAllExecute(Sender: TObject);
begin
  FView.SelectAll;
end;

{ Searched for as it stands, up to the end of its first paragraph. }
procedure TMainForm.MenuFindSelectionClick(Sender: TObject);
var
  Marked: UnicodeString;
  Stop: Integer;
begin
  // a drag may begin at the end of the paragraph before
  Marked := WithoutOuterBlanks(FView.SelectedText);
  Stop := Pos(#10, Marked);
  if Stop > 0 then
    SetLength(Marked, Stop - 1);
  Marked := Copy(WithoutOuterBlanks(Marked), 1, MaxFindSelection);
  if Marked = '' then
    Exit;
  ShowFindBar;
  RegexButton.Down := False;
  FindBox.Text := UTF8Encode(Marked);
  RunSearch(FindBox.Text, False);
end;

procedure TMainForm.MenuSpeakHereClick(Sender: TObject);
begin
  StartSpeech(FMenuPlace);
end;

procedure TMainForm.CopyText(const AText: string);
begin
  if Assigned(FOnCopyText) then
    FOnCopyText(AText)
  else
    Clipboard.AsText := AText;
end;

{ Offers <name>-UTF8.txt in the book's folder, so the habitual Enter, Enter never writes over the
  book being read: normalized text and a lossy decode would stay in it for good. Choosing the
  book's own file still saves over it (the dialog asks before it replaces a file), and a book read
  in another encoding becomes UTF-8. }
procedure TMainForm.actSaveAsExecute(Sender: TObject);
var
  Target: string;
  Asked: Boolean;
begin
  if not FSession.IsOpen then
    Exit;
  Target := ChangeFileExt(FSession.Book.Path, '') + '-UTF8.txt';
  BeginDialog;
  try
    Asked := ChooseSaveFile(Target);
  finally
    EndDialog;
  end;
  if Asked then
    SaveBookAs(Target);
end;

function TMainForm.ChooseSaveFile(var AFileName: string): Boolean;
begin
  SaveDlg.InitialDir := ExtractFilePath(AFileName);
  SaveDlg.FileName := ExtractFileName(AFileName);
  Result := SaveDlg.Execute;
  if Result then
    AFileName := SaveDlg.FileName;
end;

function TMainForm.SaveBookAs(const AFileName: string): Boolean;
var
  Target: string;
begin
  Result := False;
  if not FSession.IsOpen then
    Exit;
  Target := ExpandFileName(AFileName);
  // Minor 7: the replace would clear a read-only file's protection (and leave a read-only backup)
  if FileExists(Target) and (FileGetAttr(Target) and faReadOnly <> 0) then
  begin
    ShowNotice(Format(rsSaveReadOnly, [ExtractFileName(Target)]));
    Exit;
  end;
  try
    SaveTextAtomic(Target, UTF8Encode(WithLineEndings(FSession.Doc.Text)));
  except
    on E: Exception do
    begin
      ShowNotice(Format(rsSaveFailed, [E.Message]));
      Exit;
    end;
  end;
  Result := True;
  // the file read now is UTF-8 whatever it was read as: the next open must read it so to find
  // the same text, and the place in it
  if SameFileName(Target, FSession.Book.Path) then
  begin
    FLibrary.SetEncoding(FSession.Book, EncodingToName(beUTF8));
    SaveNow;   // a failure is a notice; the encoding stays in this run's library
  end;
  ShowStatus(Format(rsSavedAs, [ExtractFileName(Target)]));
end;

end.
