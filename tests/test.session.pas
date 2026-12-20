unit test.session;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LConvEncoding,
  tyreader.encoding, tyreader.formats, tyreader.textdoc, tyreader.layout, tyreader.pager,
  tyreader.bookshelf, tyreader.toc, tyreader.hanconv, tyreader.session, test.support;

type
  TSessionTest = class(TTestCase)
  private
    FDir, FLibFile, FA, FB, FEmpty, F200, FGbk, FLong: string;
    T1, T2: TDateTime;
    Lib, L2: TLibrary;
    S: TReaderSession;
    Err: string;            // SetTocPattern's: the regex engine's message
    SErr: TSessionError;    // Open's and ChangeEncoding's
    procedure WriteFile(const AFileName: string; const AContent: RawByteString);
    procedure AppendFile(const AFileName: string; const AContent: RawByteString);
    procedure RemoveAll;
    procedure BreakSaving;
    function RecordOf(ALibrary: TLibrary; const APath: string): TBookRecord;
    function WidthOfCodePoint(ACodePoint: Cardinal): Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OpensAndRestores;
    procedure MissingFileFailsQuietly;
    procedure LockedFileFailsQuietly;
    procedure EmptyFileOpens;
    procedure OpeningAnotherBookSavesTheFirst;
    procedure FlushWritesTheLibrary;
    procedure ChangedFileScalesThePosition;
    procedure EditedFileKeepsItsPlace;
    procedure OtherCopysLaterPlaceWinsOnReopen;
    procedure IdleCopyDoesNotOverwriteTheReadingOne;
    procedure ChangeEncodingReloadsAndRemembers;
    procedure ChangeEncodingNeedsAnOpenBook;
    procedure CloseRaisesWhenSavingFailsAndKeepsDirty;
    procedure DestroySwallowsSaveFailure;
    procedure UnreadableBookLeavesNoRecord;
    procedure LargeBooksOpenQuickly;
    procedure FailedOpenKeepsTheCurrentBook;
    procedure FailedLoadOfAKnownBookKeepsItsRecord;
    procedure FailedLoadAfterADamagedReadRewritesTheLibrary;
    procedure FailedEncodingChangeKeepsTheBook;
    procedure OpenWhenSavingThePreviousFails;
    procedure OpenSavesAtOnce;
    procedure IdleSessionDoesNotOverwriteAnotherCopysPlace;
    procedure OpeningTheSameBookAgainKeepsThePlace;
    procedure TocIsBuiltOnOpen;
    procedure TocPatternIsRememberedPerBook;
    procedure TocPatternFailingWhileMatchingChangesNothing;
    procedure AppendedTextKeepsThePlaceAndBookmarks;
    procedure AppendedTextAddsNoDuplicateBookmark;
    procedure AppendedTextAllowsABookmarkAtTheScaledPlace;
    procedure PlaceNearTheOldEndSurvivesAppending;
    procedure ChangedTextScalesThePlace;
    procedure BookmarkExcerptIsTheTextThere;
    procedure ReadingTimeAccumulates;
    procedure RelocateScalesAPlaceWithoutAnExcerpt;
    procedure StoredRuleThatFailsFallsBackToAutomatic;
    procedure ImporterChaptersAreTheToc;
    procedure FixedEncodingCannotBeChanged;
    procedure SetTocPatternNeedsAnOpenBook;
    procedure ConversionRebuildsTheDocAndToc;
    procedure ConversionConvertsImporterChapters;
    procedure PlaceStoredInOneConversionIsFoundInAnother;
    procedure ChangeEncodingKeepsTheConversion;
    procedure TocRuleFollowsTheConversion;
    procedure ConversionWithoutABook;
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';
  cLongChars = 10000;

{ ASCII text of exactly AChars characters made of numbered words, so that no two stretches
  of it read the same; another APrefix gives text that matches none of it. }
function Filler(const APrefix: string; AChars: Integer): RawByteString;
var
  S: string;
  I: Integer;
begin
  S := '';
  I := 0;
  while Length(S) < AChars do
  begin
    S := S + APrefix + Format('%.5d ', [I]);
    Inc(I);
  end;
  Result := Copy(S, 1, AChars);
end;

{ False when the platform lets another handle read a file this process holds exclusively. }
function LockIsEnforced(const AFileName: string): Boolean;
var
  Probe: TFileStream;
begin
  try
    Probe := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    Probe.Free;
    Result := False;
  except
    on Exception do
      Result := True;
  end;
end;

procedure TSessionTest.WriteFile(const AFileName: string; const AContent: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFileName, fmCreate);
  try
    if AContent <> '' then
      F.WriteBuffer(AContent[1], Length(AContent));
  finally
    F.Free;
  end;
end;

procedure TSessionTest.AppendFile(const AFileName: string; const AContent: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFileName, fmOpenReadWrite);
  try
    F.Seek(0, soEnd);
    if AContent <> '' then
      F.WriteBuffer(AContent[1], Length(AContent));
  finally
    F.Free;
  end;
end;

{ The record of the book at APath in ALibrary; nil when it has none. }
function TSessionTest.RecordOf(ALibrary: TLibrary; const APath: string): TBookRecord;
var
  Books: TBookRecords;
  I: Integer;
begin
  Books := ALibrary.Recent(ALibrary.Count);
  for I := 0 to High(Books) do
    if SameFileName(Books[I].Path, APath) then
      Exit(Books[I]);
  Result := nil;
end;

procedure TSessionTest.RemoveAll;
var
  SR: TSearchRec;
begin
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Attr and faDirectory) = 0 then
        DeleteFile(FDir + SR.Name)
      else if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        DeleteFile(FDir + SR.Name + PathDelim + 'x.txt');
        RemoveDir(FDir + SR.Name);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  RemoveDir(FDir);
end;

{ Makes the next save of library.json fail: a directory blocks the .bak name. }
procedure TSessionTest.BreakSaving;
begin
  ForceDirectories(FLibFile + '.bak');
  WriteFile(FLibFile + '.bak' + PathDelim + 'x.txt', 'x');
end;

procedure TSessionTest.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyreader-ses-' +
    IntToStr(GetProcessID) + '-' + IntToStr(GetTickCount64) + PathDelim;
  ForceDirectories(FDir);
  FLibFile := FDir + 'library.json';
  FA := FDir + 'a.txt';
  FB := FDir + 'b.txt';
  FEmpty := FDir + 'empty.txt';
  F200 := FDir + 'f200.txt';
  FGbk := FDir + 'gbk.txt';
  FLong := FDir + 'long.txt';
  WriteFile(FLong, Filler('w', cLongChars));
  WriteFile(FA, 'alpha alpha alpha alpha');
  WriteFile(FB, 'bravo bravo bravo');
  WriteFile(FEmpty, '');
  WriteFile(F200, StringOfChar('x', 200));
  WriteFile(FGbk, UTF8ToCP936(cHans));
  T1 := EncodeDate(2026, 1, 1);
  T2 := T1 + 1;
  Lib := TLibrary.Create(FLibFile);
  S := TReaderSession.Create(Lib);
  L2 := nil;
end;

procedure TSessionTest.TearDown;
begin
  L2.Free;
  S.Free;
  Lib.Free;
  RemoveAll;
end;

procedure TSessionTest.OpensAndRestores;
begin
  AssertTrue(S.Open(FA, T1, SErr));
  AssertTrue(S.Doc.Length > 0);
  AssertEquals(0, S.StartPos);
  S.NotePosition(10);
  S.Close;
  AssertFalse(S.IsOpen);
  AssertTrue(S.Open(FA, T2, SErr));
  AssertEquals(10, S.StartPos);
end;

procedure TSessionTest.MissingFileFailsQuietly;
begin
  AssertFalse(S.Open(FDir + 'nope.txt', T1, SErr));
  AssertTrue('missing', SErr = seMissing);
  AssertFalse(S.IsOpen);
  AssertNull(S.Doc);
end;

procedure TSessionTest.LockedFileFailsQuietly;
var
  Lock, Probe: TFileStream;
begin
  Lock := TFileStream.Create(FA, fmOpenReadWrite or fmShareExclusive);
  try
    Probe := nil;
    try
      Probe := TFileStream.Create(FA, fmOpenRead or fmShareDenyNone);
    except
      on EFOpenError do
        Probe := nil;
    end;
    if Probe <> nil then
    begin
      // this platform does not enforce the lock: nothing to check
      Probe.Free;
      Exit;
    end;
    AssertFalse(S.Open(FA, T1, SErr));
    AssertTrue('unreadable', SErr = seUnreadable);
    AssertFalse(S.IsOpen);
  finally
    Lock.Free;
  end;
end;

procedure TSessionTest.EmptyFileOpens;
begin
  AssertTrue(S.Open(FEmpty, T1, SErr));
  AssertEquals(0, S.Doc.Length);
end;

procedure TSessionTest.OpeningAnotherBookSavesTheFirst;
begin
  AssertTrue(S.Open(FA, T1, SErr));
  S.NotePosition(5);
  AssertTrue(S.Open(FB, T2, SErr));
  AssertEquals(5, Lib.Recent(2)[1].Position);
  L2 := TLibrary.Create(FLibFile);
  // the open saves at once: the first book's place and the second book are in the file
  AssertEquals(2, L2.Count);
  AssertEquals(5, L2.Recent(2)[1].Position);
end;

procedure TSessionTest.FlushWritesTheLibrary;
begin
  AssertTrue(S.Open(FA, T1, SErr));
  S.NotePosition(7);
  S.Flush;
  L2 := TLibrary.Create(FLibFile);
  AssertEquals(7, L2.Recent(1)[0].Position);
end;

procedure TSessionTest.ChangedFileScalesThePosition;
var
  B: TBookRecord;
begin
  B := Lib.OpenBook(F200, T1);
  B.Position := 50;
  B.TextLength := 100;
  AssertTrue(S.Open(F200, T2, SErr));
  AssertEquals(100, S.StartPos);
end;

{ New chapters appended to the file: the same book, its place where it was (the text there
  did not change). }
procedure TSessionTest.EditedFileKeepsItsPlace;
var
  Stream: TFileStream;
  More: RawByteString;
begin
  AssertTrue(S.Open(F200, T1, SErr));
  S.NotePosition(100);
  S.Close;
  More := StringOfChar('y', 200);
  Stream := TFileStream.Create(F200, fmOpenReadWrite);
  try
    Stream.Seek(0, soEnd);
    Stream.WriteBuffer(More[1], Length(More));
  finally
    Stream.Free;
  end;
  AssertTrue(S.Open(F200, T2, SErr));
  AssertEquals('one record', 1, Lib.Count);
  AssertEquals('the place stays at 100: only text after it was added', 100, S.StartPos);
  S.Close;
  L2 := TLibrary.Create(FLibFile);
  AssertEquals('one record in the file', 1, L2.Count);
  AssertEquals(TLibrary.FingerprintOf(F200), L2.Recent(1)[0].Fingerprint);
end;

{ S1 with two running copies: copy 1 reads the book, moves on to another; copy 2 reads it
  further and closes; copy 1 reopening it starts where copy 2 left it. }
procedure TSessionTest.OtherCopysLaterPlaceWinsOnReopen;
var
  S2: TReaderSession;
begin
  AssertTrue(S.Open(F200, T1, SErr));
  S.NotePosition(50);
  AssertTrue(S.Open(FB, T2, SErr));
  L2 := TLibrary.Create(FLibFile);
  S2 := TReaderSession.Create(L2);
  try
    AssertTrue(S2.Open(F200, T2, SErr));
    AssertEquals(50, S2.StartPos);
    S2.NotePosition(90);
    S2.Close;
  finally
    S2.Free;
  end;
  S.NotePosition(5);
  S.Flush;               // copy 1's periodic save while it reads the other book
  AssertTrue(S.Open(F200, T2 + 1, SErr));
  AssertEquals('where the other copy left it', 90, S.StartPos);
end;

{ A book open in two copies, read in one: the other's periodic flush stores nothing. }
procedure TSessionTest.IdleCopyDoesNotOverwriteTheReadingOne;
var
  S2: TReaderSession;
  L3: TLibrary;
begin
  AssertTrue(S.Open(F200, T1, SErr));
  S.NotePosition(50);
  S.Flush;
  L2 := TLibrary.Create(FLibFile);
  S2 := TReaderSession.Create(L2);
  try
    AssertTrue(S2.Open(F200, T2, SErr));
    S2.NotePosition(90);
    S2.Flush;
    S.Flush;             // copy 1 has not moved: nothing to store
    S2.Flush;
    S.NotePosition(50);  // still not moved
    S.Flush;
    L3 := TLibrary.Create(FLibFile);
    try
      AssertEquals(90, L3.Recent(1)[0].Position);
    finally
      L3.Free;
    end;
  finally
    S2.Free;
  end;
end;

procedure TSessionTest.ChangeEncodingReloadsAndRemembers;
begin
  AssertTrue(S.Open(FGbk, T1, SErr));
  AssertTrue(S.Doc.Text = UTF8Decode(cHans));
  AssertTrue(S.ChangeEncoding(beBig5, SErr));
  AssertEquals('big5', S.Book.Encoding);
  AssertTrue(S.Doc.Text <> UTF8Decode(cHans));
  S.Close;
  AssertTrue(S.Open(FGbk, T2, SErr));
  AssertTrue(S.Doc.Text <> UTF8Decode(cHans));
  AssertTrue(S.ChangeEncoding(beAuto, SErr));
  AssertTrue(S.Doc.Text = UTF8Decode(cHans));
end;

procedure TSessionTest.ChangeEncodingNeedsAnOpenBook;
begin
  AssertFalse('no book, no encodings', S.CanChangeEncoding);
  AssertFalse(S.ChangeEncoding(beGBK, SErr));
  AssertTrue(SErr = seNoBook);
  AssertTrue(S.Open(FGbk, T1, SErr));
  AssertTrue('a text file can be read in another', S.CanChangeEncoding);
  S.Close;
  AssertFalse('closed', S.CanChangeEncoding);
end;

procedure TSessionTest.CloseRaisesWhenSavingFailsAndKeepsDirty;
var
  Raised: Boolean;
begin
  AssertTrue(S.Open(FA, T1, SErr));
  S.Flush;
  AssertFalse(Lib.Dirty);
  BreakSaving;
  S.NotePosition(9);
  Raised := False;
  try
    S.Close;
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('close raised', Raised);
  AssertFalse(S.IsOpen);
  AssertTrue(Lib.Dirty);
  AssertEquals(9, Lib.Recent(1)[0].Position);
end;

procedure TSessionTest.DestroySwallowsSaveFailure;
var
  Other: TReaderSession;
begin
  Other := TReaderSession.Create(Lib);
  AssertTrue(Other.Open(FA, T1, SErr));
  Other.Flush;
  BreakSaving;
  Other.NotePosition(4);
  Other.Free;
  AssertTrue(Lib.Dirty);
end;

procedure TSessionTest.UnreadableBookLeavesNoRecord;
begin
  AssertFalse(S.Open(FDir + 'nope.txt', T1, SErr));
  AssertEquals(0, Lib.Count);
end;

function TSessionTest.WidthOfCodePoint(ACodePoint: Cardinal): Integer;
begin
  if ACodePoint >= $2E80 then Result := 20 else Result := 10;
end;

{ Opens a big sample the way the application does and shows the first page.
  The stages are timed on their own so a slow run says where the time goes. }
procedure TSessionTest.LargeBooksOpenQuickly;
const
  cNames: array[0..2] of string = ('gbk-10mb.txt', 'one-line.txt', 'utf8-nobom.txt');
  cLimitMs = 1500;
  cRuns = 3;
  cMinLines = 15;   // 600 px of 30 px lines with an 8 px gap at most per line: 15 lines fit for certain
var
  Dir, Path: string;
  N, RunNo: Integer;
  T0, TLoad, TDoc, TPage, TOpen: QWord;
  Content: TBookContent;
  Doc: TTextDoc;
  Pager: TReaderPager;
  Params: TLayoutParams;
  Metrics: TPagerMetrics;
  Lines: TVisibleLines;
  Worst: QWord;
  Verdict: string;
begin
  Verdict := '';
  Dir := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim;
  Params.Width := 800;
  Params.IndentChars := 0;
  Params.LetterSpacing := 0;
  Metrics.ViewHeight := 600;
  Metrics.LineHeight := 30;
  Metrics.ParaGap := 8;
  for N := 0 to High(cNames) do
  begin
    Path := Dir + cNames[N];
    if not FileExists(Path) then
    begin
      WriteLn(#10'  [skipped] ', cNames[N], ' not found; run tools/make-fixtures.ps1');
      Continue;
    end;
    Worst := 0;
    for RunNo := 1 to cRuns do
    begin
      // the stages one by one
      T0 := GetTickCount64;
      AssertTrue('load ' + cNames[N], LoadBook(Path, beAuto, Content) = leNone);
      TLoad := GetTickCount64 - T0;
      Doc := nil;
      Pager := nil;
      try
        T0 := GetTickCount64;
        Doc := TTextDoc.Create(Content.Text);
        TDoc := GetTickCount64 - T0;
        Pager := TReaderPager.Create(Doc);
        T0 := GetTickCount64;
        Pager.Configure(Params, Metrics, @WidthOfCodePoint);
        Lines := Pager.VisibleLines;
        TPage := GetTickCount64 - T0;
      finally
        Pager.Free;
        Doc.Free;
      end;
      AssertTrue(cNames[N] + ' fills the page', Length(Lines) >= cMinLines);
      // the whole path through the session
      T0 := GetTickCount64;
      AssertTrue('open ' + cNames[N], S.Open(Path, Now, SErr));
      Pager := TReaderPager.Create(S.Doc);
      try
        Pager.Configure(Params, Metrics, @WidthOfCodePoint);
        Lines := Pager.VisibleLines;
      finally
        Pager.Free;
      end;
      TOpen := GetTickCount64 - T0;
      WriteLn(#10'  ', cNames[N], ' run ', RunNo, ': decode ', TLoad, ' ms, document ', TDoc,
        ' ms, first page ', TPage, ' ms; session open + first page ', TOpen, ' ms');
      AssertTrue(cNames[N] + ' fills the page', Length(Lines) >= cMinLines);
      if TOpen > Worst then
        Worst := TOpen;
    end;
    // all runs are measured and printed before the verdict
    if Worst >= cLimitMs then
      Verdict := Verdict + cNames[N] + ' opened in ' + IntToStr(Worst) + ' ms at worst, limit ' +
        IntToStr(cLimitMs) + '; ';
  end;
  AssertEquals('', Verdict);
end;

const
  cTocBook: UTF8String = '第一章 开始'#10'正文。'#10'第二章 发展'#10'正文。'#10'第三章 结尾'#10'正文。';
  cPartBook: UTF8String = 'Part One'#10'第一章 甲'#10'正文。'#10'第二章 乙'#10'正文。'#10 +
    'Part Two'#10'第三章 丙'#10'正文。';
  cParaBook: UTF8String = '　　第一段，开头。'#10 +
    '　　雨是从傍晚开始下的。起初只是零星的几点，打在青石板上，洇出一个个铜钱大小的深色圆斑。'#10 +
    '　　第三段。';

{ Ledger L105: a failed open used to close the book being read. }
procedure TSessionTest.FailedOpenKeepsTheCurrentBook;
var
  Doc: TTextDoc;
  Book: TBookRecord;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  Doc := S.Doc;
  Book := S.Book;
  S.NotePosition(1234);
  AssertFalse(S.Open(FDir + 'nope.txt', T2, SErr));
  AssertTrue('the reason', SErr = seMissing);
  AssertTrue('the book stays open', S.IsOpen);
  AssertSame('the same book', Book, S.Book);
  AssertSame('the same document', Doc, S.Doc);
  S.Flush;
  L2 := TLibrary.Create(FLibFile);
  AssertEquals('no record for the missing file', 1, L2.Count);
  AssertEquals('the place read before the failure', 1234, RecordOf(L2, FLong).Position);
end;

procedure TSessionTest.FailedLoadOfAKnownBookKeepsItsRecord;
var
  Rec: TBookRecord;
  Lock: TFileStream;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(500);
  AssertTrue(S.Open(FA, T2, SErr));
  Rec := RecordOf(Lib, FLong);
  AssertEquals(500, Rec.Position);
  AssertFalse(Lib.Dirty);
  Lock := TFileStream.Create(FLong, fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FLong) then
      Exit;   // nothing to test where the platform does not enforce the lock
    AssertFalse(S.Open(FLong, T2 + 1, SErr));
    AssertTrue('the reason', SErr = seUnreadable);
  finally
    Lock.Free;
  end;
  AssertTrue('the book being read stays open', S.IsOpen);
  AssertEquals(FA, S.Book.Path);
  AssertEquals('the known book keeps its place', 500, Rec.Position);
  AssertTrue('and is not marked read now', Rec.LastRead = T1);
  AssertFalse('the library is untouched', Lib.Dirty);
  L2 := TLibrary.Create(FLibFile);
  AssertEquals(500, RecordOf(L2, FLong).Position);
end;

{ An importer that always fails: a file the fingerprint can read but LoadBook cannot. }
function FailingImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := '';
  AContent.Encoding := AEncoding;
  AContent.FixedEncoding := False;
  AContent.Chapters := nil;
  Result := leBadFormat;
end;

{ Final review I1: Open's read of the library found it damaged and set it aside, then the
  load failed. Memory still holds the library: it is dirty, and the next flush writes it
  back instead of leaving no library on disk. }
procedure TSessionTest.FailedLoadAfterADamagedReadRewritesTheLibrary;
var
  Broken: string;
  Rec: TBookRecord;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(1234);
  AssertTrue(S.AddBookmark(3000, T1) <> '');
  S.Flush;
  AssertFalse(Lib.Dirty);
  Broken := FDir + 'broken.fail';
  WriteFile(Broken, 'x');
  RegisterImporter('.fail', @FailingImporter);
  WriteFile(FLibFile, '{{{');
  try
    AssertFalse(S.Open(Broken, T2, SErr));
  finally
    UnregisterImporter('.fail');
  end;
  AssertTrue('the reason', SErr = seBadFormat);
  AssertEquals('the damaged file was set aside', 1, Lib.SetAsideCount);
  AssertTrue('the book being read stays open', S.IsOpen);
  AssertTrue('the library is dirty', Lib.Dirty);
  S.Flush;
  AssertFalse('written', Lib.Dirty);
  L2 := TLibrary.Create(FLibFile);
  AssertEquals('one book', 1, L2.Count);
  Rec := RecordOf(L2, FLong);
  AssertNotNull('the book being read', Rec);
  AssertEquals('its place', 1234, Rec.Position);
  AssertEquals('its bookmark', 1, Length(L2.Bookmarks(Rec)));
  AssertEquals(3000, L2.Bookmarks(Rec)[0].Position);
end;

procedure TSessionTest.FailedEncodingChangeKeepsTheBook;
var
  Doc: TTextDoc;
  Start: Integer;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(1234);
  Doc := S.Doc;
  Start := S.StartPos;
  AssertTrue(DeleteFile(FLong));
  AssertFalse(S.ChangeEncoding(beGBK, SErr));
  AssertTrue('the reason', SErr = seMissing);
  AssertSame('the same document', Doc, S.Doc);
  AssertEquals('the encoding', 'auto', S.Book.Encoding);
  AssertEquals(Start, S.StartPos);
  S.Flush;
  AssertEquals('the place', 1234, S.Book.Position);
end;

procedure TSessionTest.OpenWhenSavingThePreviousFails;
var
  Lock: TFileStream;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.Flush;
  S.NotePosition(1234);
  Lock := TFileStream.Create(FLibFile, fmOpenReadWrite or fmShareExclusive);
  try
    // nothing to test here where the platform does not enforce the lock
    if LockIsEnforced(FLibFile) then
    begin
      AssertTrue('opens although the library cannot be read', S.Open(FA, T2, SErr));
      AssertEquals(FA, S.Book.Path);
      AssertEquals('the first book''s place stays in memory', 1234,
        RecordOf(Lib, FLong).Position);
      AssertTrue('and the library dirty', Lib.Dirty);
    end;
  finally
    Lock.Free;
  end;
  // a save that raises does not stop the open either
  BreakSaving;
  S.NotePosition(3);
  AssertTrue('opens although the save raises', S.Open(FB, T2 + 1, SErr));
  AssertEquals(FB, S.Book.Path);
  AssertTrue(Lib.Dirty);
end;

procedure TSessionTest.OpenSavesAtOnce;
begin
  AssertTrue(S.Open(FA, T1, SErr));
  AssertFalse(Lib.Dirty);
  L2 := TLibrary.Create(FLibFile);
  AssertEquals(1, L2.Count);
  AssertTrue('with its LastRead', L2.Recent(1)[0].LastRead = T1);
end;

{ Ledger: idle-open-book protection relies on nothing else dirtying the library. }
procedure TSessionTest.IdleSessionDoesNotOverwriteAnotherCopysPlace;
var
  R: TBookRecord;
  L3: TLibrary;
  Marks: TBookmarks;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(100);
  S.Flush;
  L2 := TLibrary.Create(FLibFile);
  R := RecordOf(L2, FLong);
  L2.SetPlace(R, 5000, R.TextLength, '');
  L2.Save;
  AssertTrue(S.AddBookmark(3000, T2) <> '');
  AssertTrue('the bookmark makes the library dirty', Lib.Dirty);
  S.Flush;
  S.Flush;   // the first save read the other copy's place: still not this copy's to store
  L3 := TLibrary.Create(FLibFile);
  try
    R := RecordOf(L3, FLong);
    AssertEquals('the other copy''s place', 5000, R.Position);
    Marks := L3.Bookmarks(R);
    AssertEquals('this copy''s bookmark', 1, Length(Marks));
    AssertEquals(3000, Marks[0].Position);
  finally
    L3.Free;
  end;
end;

procedure TSessionTest.OpeningTheSameBookAgainKeepsThePlace;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(1234);
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals(1234, S.StartPos);
  AssertEquals(1, Lib.Count);
end;

procedure TSessionTest.TocIsBuiltOnOpen;
var
  Path: string;
begin
  Path := FDir + 'toc.txt';
  WriteFile(Path, cTocBook);
  AssertEquals('no book, no TOC', 0, Length(S.Toc));
  AssertTrue(S.Open(Path, T1, SErr));
  AssertEquals(3, Length(S.Toc));
  AssertEquals(0, S.Toc[0].Position);
  AssertTrue(S.Toc[2].Title = UTF8Decode('第三章 结尾'));
  AssertFalse(S.TocTruncated);
  S.Close;
  AssertEquals('closed, no TOC', 0, Length(S.Toc));
end;

procedure TSessionTest.TocPatternIsRememberedPerBook;
var
  Path: string;
begin
  Path := FDir + 'parts.txt';
  WriteFile(Path, cPartBook);
  AssertTrue(S.Open(Path, T1, SErr));
  AssertEquals('automatic: the chapters', 3, Length(S.Toc));
  AssertTrue(S.SetTocPattern('^Part', Err));
  AssertEquals(2, Length(S.Toc));
  AssertEquals('^Part', S.Book.TocPattern);
  AssertTrue(S.Open(FA, T2, SErr));
  AssertEquals('another book: automatic', 0, Length(S.Toc));
  AssertTrue(S.Open(Path, T2 + 1, SErr));
  AssertEquals('the book''s rule is in force', 2, Length(S.Toc));
  AssertTrue(S.Toc[1].Title = 'Part Two');
  AssertFalse(S.SetTocPattern('(', Err));
  AssertTrue('the reason', Err <> '');
  AssertEquals('the TOC is unchanged', 2, Length(S.Toc));
  AssertEquals('the rule is unchanged', '^Part', S.Book.TocPattern);
  L2 := TLibrary.Create(FLibFile);
  AssertEquals('the rule is in the file', '^Part', RecordOf(L2, Path).TocPattern);
end;

{ A rule that compiles but makes the engine raise while matching changes nothing. }
procedure TSessionTest.TocPatternFailingWhileMatchingChangesNothing;
var
  Path: string;
  Before: TTocEntries;
  I: Integer;
begin
  Path := FDir + 'toc.txt';
  WriteFile(Path, cTocBook);   // every line holds characters above U+00FF: run there
  AssertTrue(S.Open(Path, T1, SErr));
  Before := Copy(S.Toc);
  AssertEquals(3, Length(Before));
  AssertFalse(Lib.Dirty);
  AssertFalse(S.SetTocPattern(LoopStackPattern, Err));
  AssertTrue('failed while matching: ' + Err, Pos('loop stack', Err) > 0);
  AssertEquals('the TOC is unchanged', Length(Before), Length(S.Toc));
  for I := 0 to High(Before) do
  begin
    AssertEquals(Before[I].Position, S.Toc[I].Position);
    AssertTrue(Before[I].Title = S.Toc[I].Title);
  end;
  AssertEquals('the rule is unchanged', '', S.Book.TocPattern);
  AssertFalse('nothing to save', Lib.Dirty);
end;

procedure TSessionTest.AppendedTextKeepsThePlaceAndBookmarks;
var
  Marks: TBookmarks;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(1000);
  AssertTrue(S.AddBookmark(3000, T1) <> '');
  S.Close;
  AppendFile(FLong, Filler('v', cLongChars));
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals(2 * cLongChars, S.Doc.Length);
  AssertEquals('the place', 1000, S.StartPos);
  Marks := S.Bookmarks;
  AssertEquals(1, Length(Marks));
  AssertEquals('the bookmark', 3000, Marks[0].Position);
end;

{ Ruling R3: the duplicate check sees the bookmarks where the user sees them. }
procedure TSessionTest.AppendedTextAddsNoDuplicateBookmark;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  AssertTrue(S.AddBookmark(3000, T1) <> '');
  S.Close;
  AppendFile(FLong, Filler('v', cLongChars));
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals('one is already there', '', S.AddBookmark(3000, T2));
  AssertEquals(1, Length(S.Bookmarks));
end;

{ Ruling R5a: a bookmark relocated by its excerpt leaves no phantom at its scaled place. }
procedure TSessionTest.AppendedTextAllowsABookmarkAtTheScaledPlace;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  AssertTrue(S.AddBookmark(3000, T1) <> '');
  S.Close;
  AppendFile(FLong, Filler('v', cLongChars));
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals('where it was', 3000, S.Bookmarks[0].Position);
  AssertTrue('the scaled place is free', S.AddBookmark(6000, T2) <> '');
  AssertEquals(2, Length(S.Bookmarks));
  AssertEquals('the bookmark''s own place is not', '', S.AddBookmark(3000, T2));
  AssertEquals(2, Length(S.Bookmarks));
end;

{ The text at the place ran to the old end: its excerpt is shorter than the limit. }
procedure TSessionTest.PlaceNearTheOldEndSurvivesAppending;
var
  Path: string;
  Place: Integer;
begin
  Path := FDir + 'near.txt';
  WriteFile(Path, cHans + cHans + cHans);
  AssertTrue(S.Open(Path, T1, SErr));
  Place := S.Doc.Length - 10;
  S.NotePosition(Place);
  S.Close;
  AppendFile(Path, cHans + cHans + cHans);
  AssertTrue(S.Open(Path, T2, SErr));
  AssertEquals(Place, S.StartPos);
end;

procedure TSessionTest.ChangedTextScalesThePlace;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.NotePosition(1000);
  S.Close;
  WriteFile(FLong, Filler('z', 2 * cLongChars));
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals(1, Lib.Count);
  AssertEquals(2000, S.StartPos);
end;

procedure TSessionTest.BookmarkExcerptIsTheTextThere;
var
  Path, Id: string;
  Place: Integer;
  Marks: TBookmarks;
  First: string;
begin
  Path := FDir + 'paras.txt';
  WriteFile(Path, cParaBook);
  AssertTrue(S.Open(Path, T1, SErr));
  Place := S.Doc.ParaStart(1);
  Id := S.AddBookmark(Place, T1);
  AssertTrue(Id <> '');
  Marks := S.Bookmarks;
  AssertEquals(1, Length(Marks));
  AssertEquals(Id, Marks[0].Id);
  AssertEquals(Place, Marks[0].Position);
  AssertEquals(S.Doc.Length, Marks[0].TextLength);
  AssertEquals(string(UTF8Encode(S.Doc.Excerpt(Place, 30))), Marks[0].Excerpt);
  First := UTF8String('雨');
  AssertEquals('the paragraph''s first character, not its indent', First,
    Copy(Marks[0].Excerpt, 1, Length(First)));
end;

procedure TSessionTest.ReadingTimeAccumulates;
begin
  AssertTrue(S.Open(FLong, T1, SErr));
  S.AddReadingTime(1);
  S.AddReadingTime(1);
  S.AddReadingTime(1);
  AssertEquals(3, S.ReadSeconds);
  S.Flush;
  S.Close;
  AssertEquals('no book, no time', 0, S.ReadSeconds);
  AssertTrue(S.Open(FLong, T2, SErr));
  AssertEquals('kept across reopen', 3, S.ReadSeconds);
  L2 := TLibrary.Create(FLibFile);
  AssertEquals('and in the file', 3, RecordOf(L2, FLong).ReadSeconds);
end;

{ Phase-2 M13: what TLibrary.RestoredPosition's test checked, on the function the session uses. }
procedure TSessionTest.RelocateScalesAPlaceWithoutAnExcerpt;

  function Relocated(APos, AOldLength, ANewLength: Integer): Integer;
  var
    Doc: TTextDoc;
  begin
    Doc := TTextDoc.Create(UnicodeString(StringOfChar('x', ANewLength)));
    try
      AssertEquals(ANewLength, Doc.Length);
      Result := RelocatePosition(Doc, APos, AOldLength, '');
    finally
      Doc.Free;
    end;
  end;

begin
  AssertEquals('the same length', 500, Relocated(500, 1000, 1000));
  AssertEquals('twice as long', 1000, Relocated(500, 1000, 2000));
  AssertEquals('half as long', 250, Relocated(500, 1000, 500));
  AssertEquals('no length known', 0, Relocated(500, 0, 300));
  AssertEquals('at the end', 900, Relocated(900, 900, 900));
  AssertEquals('never past the end', 100, Relocated(5000, 5000, 100));
end;

{ Phase-2 T5: a rule in the library that fails -- it no longer compiles (the file was edited by
  hand) or it makes the engine raise while matching -- leaves the book with the automatic TOC. }
procedure TSessionTest.StoredRuleThatFailsFallsBackToAutomatic;
var
  Path: string;
  B: TBookRecord;
begin
  Path := FDir + 'toc.txt';
  WriteFile(Path, cTocBook);
  B := Lib.OpenBook(Path, T1);
  Lib.SetTocPattern(B, '(');
  AssertTrue(S.Open(Path, T2, SErr));
  AssertEquals('the automatic chapters', 3, Length(S.Toc));
  AssertTrue(S.Toc[2].Title = UTF8Decode('第三章 结尾'));
  S.Close;
  Lib.SetTocPattern(RecordOf(Lib, Path), UTF8Encode(LoopStackPattern));
  AssertTrue(S.Open(Path, T2 + 1, SErr));
  AssertEquals('automatic again', 3, Length(S.Toc));
  AssertTrue(S.Toc[0].Title = UTF8Decode('第一章 开始'));
end;

{ An importer with chapters of its own and a fixed encoding, as UMD and EPUB have: the text is
  cPartBook, normalized; its chapters are the two parts, under names of their own. }
function ChapterImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := NormalizeText(UTF8Decode(cPartBook));
  AContent.Encoding := beUTF16LE;
  AContent.FixedEncoding := True;
  SetLength(AContent.Chapters, 2);
  AContent.Chapters[0].Title := 'One';
  AContent.Chapters[0].Position := 0;
  AContent.Chapters[1].Title := 'Two';
  AContent.Chapters[1].Position := Pos(UnicodeString('Part Two'), AContent.Text) - 1;
  Result := leNone;
end;

procedure TSessionTest.ImporterChaptersAreTheToc;
var
  Path: string;

  procedure CheckOwnChapters(const AMsg: string);
  begin
    AssertEquals(AMsg, 2, Length(S.Toc));
    AssertTrue(AMsg, S.Toc[0].Title = 'One');
    AssertEquals(AMsg, 0, S.Toc[0].Position);
    AssertTrue(AMsg, S.Toc[1].Title = 'Two');
    AssertEquals(AMsg, Pos(UnicodeString('Part Two'), S.Doc.Text) - 1, S.Toc[1].Position);
    AssertFalse(AMsg, S.TocTruncated);
  end;

begin
  Path := FDir + 'own.chap';
  WriteFile(Path, 'x');
  RegisterImporter('.chap', @ChapterImporter);
  try
    AssertTrue(S.Open(Path, T1, SErr));
    CheckOwnChapters('no rule: the importer''s chapters');
    AssertTrue(S.SetTocPattern('^第', Err));
    AssertEquals('a rule: its chapters', 3, Length(S.Toc));
    AssertTrue(S.Toc[2].Title = UTF8Decode('第三章 丙'));
    S.Close;
    AssertTrue(S.Open(Path, T2, SErr));
    AssertEquals('the rule is kept', 3, Length(S.Toc));
    AssertTrue(S.SetTocPattern('', Err));
    CheckOwnChapters('the rule cleared: the importer''s chapters again');
    AssertEquals('', S.Book.TocPattern);
    AssertTrue(S.Open(FA, T2, SErr));
    AssertEquals('a text file: automatic', 0, Length(S.Toc));
    // a stored rule that fails
    Lib.SetTocPattern(RecordOf(Lib, Path), '(');
    AssertTrue(S.Open(Path, T2 + 1, SErr));
    CheckOwnChapters('a stored rule that fails: the importer''s chapters');
  finally
    UnregisterImporter('.chap');
  end;
end;

procedure TSessionTest.FixedEncodingCannotBeChanged;
var
  Path: string;
  Doc: TTextDoc;
begin
  Path := FDir + 'own.chap';
  WriteFile(Path, 'x');
  RegisterImporter('.chap', @ChapterImporter);
  try
    AssertTrue(S.Open(Path, T1, SErr));
    AssertFalse('the format fixes the encoding', S.CanChangeEncoding);
    Doc := S.Doc;
    AssertFalse(S.ChangeEncoding(beGBK, SErr));
    AssertTrue(SErr = seBadFormat);
    AssertSame('the same document', Doc, S.Doc);
    AssertEquals('the encoding is not stored', 'auto', S.Book.Encoding);
    AssertTrue(S.Open(FGbk, T2, SErr));
    AssertTrue('a text file again', S.CanChangeEncoding);
  finally
    UnregisterImporter('.chap');
  end;
end;

procedure TSessionTest.SetTocPatternNeedsAnOpenBook;
begin
  Err := 'x';
  AssertFalse(S.SetTocPattern('^Part', Err));
  AssertEquals('no message of its own', '', Err);
end;

procedure TSessionTest.ConversionRebuildsTheDocAndToc;
var
  Path: string;
  Plain: UnicodeString;
  Before: TTocEntries;
  I: Integer;
begin
  Path := FDir + 'toc.txt';
  WriteFile(Path, cTocBook);
  AssertTrue(S.Open(Path, T1, SErr));
  AssertTrue('no conversion by default', S.Conversion = hcNone);
  Plain := S.Doc.Text;
  Before := Copy(S.Toc);
  S.NotePosition(12);
  S.SetConversion(hcTraditional);
  AssertTrue(S.Conversion = hcTraditional);
  AssertTrue('the text is converted', S.Doc.Text = ConvertHan(Plain, hcTraditional));
  AssertTrue(Pos(UTF8Decode('第二章 發展'), S.Doc.Text) > 0);
  AssertEquals('the same length', Length(Plain), S.Doc.Length);
  AssertEquals(Length(Before), Length(S.Toc));
  for I := 0 to High(Before) do
  begin
    AssertEquals('the same place', Before[I].Position, S.Toc[I].Position);
    AssertTrue('the title converted', S.Toc[I].Title = ConvertHan(Before[I].Title, hcTraditional));
  end;
  AssertTrue(S.Toc[2].Title = UTF8Decode('第三章 結尾'));
  AssertEquals('StartPos unchanged', 0, S.StartPos);
  S.SetConversion(hcSimplified);
  AssertTrue('from the original text', S.Doc.Text = ConvertHan(Plain, hcSimplified));
  S.SetConversion(hcNone);
  AssertTrue('back to the original', S.Doc.Text = Plain);
  AssertTrue(S.Toc[1].Title = UTF8Decode('第二章 发展'));
  // the place noted before the conversions is still the one stored
  S.Close;
  AssertTrue(S.Open(Path, T2, SErr));
  AssertEquals(12, S.StartPos);
end;

{ cTocBook, normalized, with chapters of its own that read differently in traditional. }
function HanChapterImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := NormalizeText(UTF8Decode(cTocBook));
  AContent.Encoding := beUTF16LE;
  AContent.FixedEncoding := True;
  SetLength(AContent.Chapters, 2);
  AContent.Chapters[0].Title := UTF8Decode('开始');
  AContent.Chapters[0].Position := 0;
  AContent.Chapters[1].Title := UTF8Decode('发展');
  AContent.Chapters[1].Position := Pos(UTF8Decode('第二章'), AContent.Text) - 1;
  Result := leNone;
end;

procedure TSessionTest.ConversionConvertsImporterChapters;
var
  Path: string;
begin
  Path := FDir + 'own.hanc';
  WriteFile(Path, 'x');
  RegisterImporter('.hanc', @HanChapterImporter);
  try
    S.SetConversion(hcTraditional);
    AssertTrue(S.Open(Path, T1, SErr));
    AssertEquals(2, Length(S.Toc));
    AssertTrue('opened converted', S.Toc[0].Title = UTF8Decode('開始'));
    AssertTrue(S.Toc[1].Title = UTF8Decode('發展'));
    AssertEquals(Pos(UTF8Decode('第二章'), S.Doc.Text) - 1, S.Toc[1].Position);
    S.SetConversion(hcNone);
    AssertTrue('from the importer''s own titles', S.Toc[1].Title = UTF8Decode('发展'));
    S.SetConversion(hcTraditional);
    AssertTrue(S.SetTocPattern('^第', Err));
    AssertTrue('a rule: titles from the converted text',
      S.Toc[1].Title = UTF8Decode('第二章 發展'));
    AssertTrue(S.SetTocPattern('', Err));
    AssertTrue('the importer''s again, converted', S.Toc[1].Title = UTF8Decode('發展'));
  finally
    UnregisterImporter('.hanc');
  end;
end;

{ A place and a bookmark stored while the book showed simplified are found by their excerpts
  when it shows traditional and the text has grown, and the other way round. }
procedure TSessionTest.PlaceStoredInOneConversionIsFoundInAnother;
var
  Path: string;
  Book: RawByteString;
  I: Integer;
  Marks: TBookmarks;
begin
  Path := FDir + 'hans.txt';
  Book := '';
  for I := 1 to 20 do
    Book := Book + cHans;
  WriteFile(Path, Book);
  AssertTrue(S.Open(Path, T1, SErr));
  S.NotePosition(100);
  AssertTrue(S.AddBookmark(200, T1) <> '');
  S.Close;
  AppendFile(Path, Book);
  S.SetConversion(hcTraditional);
  AssertTrue(S.Open(Path, T2, SErr));
  AssertTrue('shown traditional', Pos(UTF8Decode('簡體'), S.Doc.Text) > 0);
  AssertEquals('the place, not scaled', 100, S.StartPos);
  Marks := S.Bookmarks;
  AssertEquals(1, Length(Marks));
  AssertEquals('the bookmark, not scaled', 200, Marks[0].Position);
  // stored while traditional, found while simplified
  S.NotePosition(150);
  S.Close;
  AppendFile(Path, Book);
  S.SetConversion(hcNone);
  AssertTrue(S.Open(Path, T2 + 1, SErr));
  AssertEquals(150, S.StartPos);
  AssertEquals(200, S.Bookmarks[0].Position);
end;

procedure TSessionTest.ChangeEncodingKeepsTheConversion;
var
  Big5Text: UnicodeString;
begin
  S.SetConversion(hcTraditional);
  AssertTrue(S.Open(FGbk, T1, SErr));
  AssertTrue(S.Doc.Text = ConvertHan(UTF8Decode(cHans), hcTraditional));
  AssertTrue(S.ChangeEncoding(beBig5, SErr));
  S.SetConversion(hcNone);
  Big5Text := S.Doc.Text;
  AssertTrue('read as Big5', Big5Text <> UTF8Decode(cHans));
  S.SetConversion(hcTraditional);
  AssertTrue('the original is the Big5 reading', S.Doc.Text = ConvertHan(Big5Text, hcTraditional));
  AssertTrue(S.ChangeEncoding(beAuto, SErr));
  AssertTrue('still traditional', S.Doc.Text = ConvertHan(UTF8Decode(cHans), hcTraditional));
  AssertTrue(S.Conversion = hcTraditional);
end;

{ Review M2: a rule keeps the characters it was typed in, and finds the chapters whatever the
  book is shown in: it is converted as the text is before it is used. }
procedure TSessionTest.TocRuleFollowsTheConversion;
const
  cSections: UTF8String = '第1节 开始'#10'正文。'#10'第2节 发展'#10'正文。'#10'第3节 结尾'#10'正文。';
  cRule: UTF8String = '^第[0-9]+节';
var
  Path: string;
begin
  Path := FDir + 'sections.txt';
  WriteFile(Path, cSections);
  AssertTrue(S.Open(Path, T1, SErr));
  AssertTrue(S.SetTocPattern(UTF8Decode(cRule), Err));
  AssertEquals('the rule as typed', 3, Length(S.Toc));
  S.SetConversion(hcTraditional);
  AssertTrue('shown traditional', Pos(UTF8Decode('第2節 發展'), S.Doc.Text) > 0);
  AssertEquals('the simplified rule finds the traditional chapters', 3, Length(S.Toc));
  AssertTrue(S.Toc[1].Title = UTF8Decode('第2節 發展'));
  AssertTrue('stored as typed', UTF8Decode(S.Book.TocPattern) = UTF8Decode(cRule));
  // set while traditional, and when the book is opened again so
  AssertTrue(S.SetTocPattern(UTF8Decode(cRule), Err));
  AssertEquals(3, Length(S.Toc));
  AssertTrue(UTF8Decode(S.Book.TocPattern) = UTF8Decode(cRule));
  S.Close;
  AssertTrue(S.Open(Path, T2, SErr));
  AssertEquals('reopened traditional', 3, Length(S.Toc));
  // a rule typed in traditional finds the chapters shown in simplified
  S.SetConversion(hcSimplified);
  AssertTrue(S.SetTocPattern(UTF8Decode('^第[0-9]+節'), Err));
  AssertEquals(3, Length(S.Toc));
  AssertTrue(S.Toc[2].Title = UTF8Decode('第3节 结尾'));
end;

procedure TSessionTest.ConversionWithoutABook;
begin
  S.SetConversion(hcSimplified);
  AssertTrue(S.Conversion = hcSimplified);
  AssertNull(S.Doc);
  AssertEquals(0, Length(S.Toc));
  S.Close;
  AssertTrue('a global setting: closing keeps it', S.Conversion = hcSimplified);
end;

initialization
  RegisterTest(TSessionTest);
end.
