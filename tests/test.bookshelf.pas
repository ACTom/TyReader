unit test.bookshelf;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, fpjson,
  tyreader.jsonfile, tyreader.bookshelf, test.support;

type
  TLibraryTest = class(TTestCase)
  private
    FDir, FLibFile, FA, FB, FC, FCopyOfA, FMoved: string;
    T1, T2, T3: TDateTime;
    L, L2: TLibrary;
    procedure WriteFile(const AFileName, AContent: string);
    function FileText(const AFileName: string): RawByteString;
    procedure WriteLibrary(AVersion: Integer; const AId: string; const ABooks: array of string);
    function LibraryIdOnDisk: string;
    procedure RemoveAll;
    function Reload: TLibrary;
    function PositionIn(ALib: TLibrary; const ATitle: string): Integer;
    function Titled(ALib: TLibrary; const ATitle: string): TBookRecord;
    function MarkIds(ALib: TLibrary; const ATitle: string): string;
    procedure WriteMarkedLibrary(const AId: string; const AMarks: array of string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FingerprintFollowsContent;
    procedure FingerprintFormat;
    procedure OpenCreatesThenFinds;
    procedure MovedFileKeepsItsRecord;
    procedure EditedFileIsAdoptedByPath;
    procedure UnreadableFileGivesNil;
    procedure PersistsAcrossInstances;
    procedure RestoredPositionScales;
    procedure CorruptRecordDoesNotBreakRestore;
    procedure ScalePositionClampsBeforeNarrowing;
    procedure RecentIsNewestFirst;
    procedure RemoveForgets;
    procedure CorruptLibraryStartsEmpty;
    procedure SaveIsSkippedWhenClean;
    procedure SaveFailureKeepsDirty;
    procedure LastReadRoundTrips;
    procedure BadRecordsAreSkippedOnLoad;
    procedure UnreadableLibraryIsNeverOverwritten;
    procedure TwoCopiesKeepBothBooks;
    procedure UntouchedBookIsNotRevertedByTheOtherCopy;
    procedure RemovedBookStaysRemoved;
    procedure OtherCopysLaterPositionWins;
    procedure BookRemovedElsewhereStaysRemoved;
    procedure SamePositionDoesNotTouch;
    procedure BookBeingReadSurvivesRemovalElsewhere;
    procedure WritesFormatVersion2;
    procedure ReadsVersion1Files;
    procedure NewerFormatIsNeverOverwritten;
    procedure RebuiltLibraryDoesNotDropBooks;
    procedure RemovedElsewhereStillDropsWithTheSameId;
    procedure CorruptMidRunCountsASetAside;
    procedure CorruptFileFoundByAReloadIsRewritten;
    procedure MissingFileFoundByAReloadIsRewritten;
    procedure ReloadPicksUpAnotherCopysPosition;
    procedure FindPathPrefersTheNewest;
    procedure RebuildAfterAMissingReadIsStillSeen;
    procedure RebuildAfterAnIdlessReadIsStillSeen;
    procedure BookmarksRoundTrip;
    procedure DuplicateBookmarkIsRefused;
    procedure DuplicateCheckIsPerText;
    procedure RenameAndRemoveBookmark;
    procedure BookmarkChangesDoNotTouchThePlace;
    procedure BookmarksFromTwoCopiesMerge;
    procedure BookBeingReadKeepsItsBookmarks;
    procedure BookmarkRemovedElsewhereStaysRemoved;
    procedure BookmarkRemovedHereIsNotRevived;
    procedure RebuiltLibraryKeepsBookmarks;
    procedure TocPatternReadingTimeAndExcerptRoundTrip;
    procedure Version1RecordsHaveDefaults;
    procedure SameValuesDoNotDirty;
    procedure BadBookmarksAreSkippedOnLoad;
    procedure BookmarkIdsDoNotRepeatAcrossCopies;
    procedure TwoCopiesAddTheirReadingTime;
    procedure ReadingTimeDoesNotTouchThePlace;
    procedure ReadingTimeSurvivesAFailedSave;
    procedure SetTocPatternKeepsAnotherCopysPlace;
    procedure SetEncodingKeepsAnotherCopysPlace;
    procedure PlaceChangeKeepsAnotherCopysEncoding;
    procedure SaveWaitsForTheLock;
    procedure SaveSkipsWhenLocked;
    procedure UnreadableFileCountsAsSkipped;
    procedure SkippedSaveKeepsBookmarkMarks;
    procedure FailedWriteKeepsBookmarkMarks;
    procedure UncreatableLockFailsTheSaveAtOnce;
    procedure ReadOnlyLockFileFailsTheSaveAtOnce;
  end;

implementation

type
  { Another copy's save ending: frees ALock after ADelayMs, from a thread of its own. }
  TLockReleaser = class(TThread)
  private
    FLock: TFileLock;
    FDelayMs: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(ALock: TFileLock; ADelayMs: Integer);
  end;

constructor TLockReleaser.Create(ALock: TFileLock; ADelayMs: Integer);
begin
  FLock := ALock;
  FDelayMs := ADelayMs;
  inherited Create(False);
end;

procedure TLockReleaser.Execute;
begin
  Sleep(FDelayMs);
  FreeAndNil(FLock);
end;

const
  IdX = '0123456789abcdef0123456789abcdef';
  IdY = 'fedcba9876543210fedcba9876543210';
  Stamp1 = '2025-01-01T08:00:00';
  Stamp2 = '2025-06-01T08:00:00';
  M1 = 'm0000000000000001';
  M2 = 'm0000000000000002';

{ One record of a hand-written library file. }
function BookJson(const AFingerprint, APath, ATitle: string; APosition: Integer;
  const ALastRead: string): string;
begin
  Result := Format('{"fingerprint": "%s", "path": "%s", "title": "%s", "position": %d, ' +
    '"textLength": 1000, "encoding": "auto", "lastRead": "%s"}',
    [StringToJSONString(AFingerprint), StringToJSONString(APath),
     StringToJSONString(ATitle), APosition, ALastRead]);
end;

{ One bookmark of a hand-written library file. }
function MarkJson(const AId: string; APosition: Integer): string;
begin
  Result := Format('{"id": "%s", "position": %d, "textLength": 1000, "name": "", ' +
    '"excerpt": "text", "created": "%s"}', [AId, APosition, Stamp1]);
end;

{ BookJson with a "bookmarks" member of AMarks (MarkJson texts). }
function MarkedBookJson(const AFingerprint, APath, ATitle: string; APosition: Integer;
  const AMarks: array of string): string;
var
  I: Integer;
begin
  Result := BookJson(AFingerprint, APath, ATitle, APosition, Stamp1);
  Delete(Result, Length(Result), 1);   // the closing brace
  Result := Result + ', "bookmarks": [';
  for I := 0 to High(AMarks) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + AMarks[I];
  end;
  Result := Result + ']}';
end;

procedure TLibraryTest.WriteFile(const AFileName, AContent: string);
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

function TLibraryTest.FileText(const AFileName: string): RawByteString;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Length(Result) > 0 then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ The library file as another copy would leave it: format AVersion, ABooks (BookJson
  texts), and no "libraryId" when AId is ''. }
procedure TLibraryTest.WriteLibrary(AVersion: Integer; const AId: string;
  const ABooks: array of string);
var
  Text: string;
  I: Integer;
begin
  Text := '{"version": ' + IntToStr(AVersion);
  if AId <> '' then
    Text := Text + ', "libraryId": "' + AId + '"';
  Text := Text + ', "books": [';
  for I := 0 to High(ABooks) do
  begin
    if I > 0 then
      Text := Text + ', ';
    Text := Text + ABooks[I];
  end;
  WriteFile(FLibFile, Text + ']}');
end;

function TLibraryTest.LibraryIdOnDisk: string;
var
  Root: TJSONObject;
begin
  AssertTrue('the library file reads', LoadJsonObject(FLibFile, Root) = jlOk);
  try
    Result := Root.Strings['libraryId'];
  finally
    Root.Free;
  end;
end;

procedure TLibraryTest.RemoveAll;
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

procedure TLibraryTest.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyreader-lib-' +
    IntToStr(GetProcessID) + '-' + IntToStr(GetTickCount64) + PathDelim;
  ForceDirectories(FDir);
  FLibFile := FDir + 'library.json';
  FA := FDir + 'a.txt';
  FB := FDir + 'b.txt';
  FC := FDir + 'c.txt';
  FCopyOfA := FDir + 'copy-of-a.txt';
  FMoved := FDir + 'moved.txt';
  WriteFile(FA, 'alpha alpha alpha');
  WriteFile(FB, 'bravo bravo');
  WriteFile(FC, 'charlie charlie charlie charlie');
  WriteFile(FCopyOfA, 'alpha alpha alpha');
  T1 := EncodeDate(2026, 1, 1);
  T2 := T1 + 1;
  T3 := T1 + 2;
  L := TLibrary.Create(FLibFile);
  L2 := nil;
end;

procedure TLibraryTest.TearDown;
begin
  L2.Free;
  L.Free;
  RemoveAll;
end;

procedure TLibraryTest.FingerprintFollowsContent;
begin
  AssertEquals(TLibrary.FingerprintOf(FA), TLibrary.FingerprintOf(FCopyOfA));
  AssertTrue(TLibrary.FingerprintOf(FA) <> TLibrary.FingerprintOf(FB));
  AssertEquals('', TLibrary.FingerprintOf(FDir + 'nope.txt'));
end;

procedure TLibraryTest.FingerprintFormat;
var
  Fp: string;
  I: Integer;
begin
  Fp := TLibrary.FingerprintOf(FA);
  AssertEquals(IntToStr(Length('alpha alpha alpha')) + '-', Copy(Fp, 1, 3));
  AssertEquals(2 + 1 + 32, Length(Fp));
  for I := 4 to Length(Fp) do
    AssertTrue(Fp[I] in ['0'..'9', 'a'..'f']);
end;

procedure TLibraryTest.OpenCreatesThenFinds;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  AssertEquals('a', B.Title);
  AssertEquals(0, B.Position);
  AssertEquals('auto', B.Encoding);
  AssertSame(B, L.OpenBook(FA, T2));
  AssertEquals(1, L.Count);
end;

procedure TLibraryTest.MovedFileKeepsItsRecord;
var
  B, B2: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  L.SetPlace(B, 123, 1000, '');
  AssertTrue(RenameFile(FA, FMoved));
  B2 := L.OpenBook(FMoved, T2);
  AssertSame(B, B2);
  AssertEquals(FMoved, B2.Path);
  AssertEquals('moved', B2.Title);
  AssertEquals(123, B2.Position);
end;

procedure TLibraryTest.EditedFileIsAdoptedByPath;
var
  B, B2: TBookRecord;
  OldFp: string;
  Created: Boolean;
begin
  B := L.OpenBook(FA, T1);
  L.SetPlace(B, 10, 17, '');
  OldFp := B.Fingerprint;
  L.Save;
  WriteFile(FA, 'alpha alpha alpha alpha alpha alpha');   // edited: twice as long
  B2 := L.OpenBook(FA, T2, Created);
  AssertSame('the same record', B, B2);
  AssertFalse('not a new book', Created);
  AssertEquals(1, L.Count);
  AssertEquals(TLibrary.FingerprintOf(FA), B2.Fingerprint);
  AssertTrue(B2.Fingerprint <> OldFp);
  AssertEquals('position kept for scaling', 10, B2.Position);
  AssertEquals(17, B2.TextLength);
  AssertEquals(20, L.RestoredPosition(B2, 34));
  L.Save;
  L2 := Reload;
  AssertEquals('the old fingerprint is gone from the file', 1, L2.Count);
  AssertEquals(B2.Fingerprint, L2.Recent(1)[0].Fingerprint);
end;

procedure TLibraryTest.UnreadableFileGivesNil;
begin
  AssertNull(L.OpenBook(FDir + 'nope.txt', T1));
end;

procedure TLibraryTest.PersistsAcrossInstances;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  L.SetPlace(B, 77, 500, '');
  L.Save;
  L2 := TLibrary.Create(FLibFile);
  AssertEquals(1, L2.Count);
  AssertEquals(77, L2.Recent(1)[0].Position);
  AssertEquals(500, L2.Recent(1)[0].TextLength);
end;

procedure TLibraryTest.RestoredPositionScales;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  B.Position := 500;  B.TextLength := 1000;
  AssertEquals(500, L.RestoredPosition(B, 1000));
  AssertEquals(1000, L.RestoredPosition(B, 2000));
  AssertEquals(250, L.RestoredPosition(B, 500));
  B.TextLength := 0;
  AssertEquals(0, L.RestoredPosition(B, 300));
  B.Position := 900;  B.TextLength := 900;
  AssertEquals(900, L.RestoredPosition(B, 900));
  B.Position := 5000;  B.TextLength := 5000;
  AssertEquals(100, L.RestoredPosition(B, 100));
end;

procedure TLibraryTest.CorruptRecordDoesNotBreakRestore;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  B.Position := 5000;  B.TextLength := 10;
  AssertEquals(20000000, L.RestoredPosition(B, 20000000));
  // 500 * 8589935 wraps to a small positive Integer when narrowed too early
  AssertEquals(8589935, L.RestoredPosition(B, 8589935));
end;

procedure TLibraryTest.ScalePositionClampsBeforeNarrowing;
begin
  AssertEquals(20000000, ScalePosition(5000, 10, 20000000));
  AssertEquals(2000000000, ScalePosition(2000000000, 1, 2000000000));
  AssertEquals(0, ScalePosition(-5, 100, 200));
  AssertEquals(0, ScalePosition(50, 100, 0));
  AssertEquals(0, ScalePosition(50, 0, 300));
  AssertEquals(1000, ScalePosition(500, 1000, 2000));
  AssertEquals(900, ScalePosition(900, 900, 900));
  AssertEquals(900, ScalePosition(950, 900, 900));
end;

procedure TLibraryTest.RecentIsNewestFirst;
var
  R: TBookRecords;
begin
  L.OpenBook(FA, T1);
  L.OpenBook(FB, T3);
  L.OpenBook(FC, T2);
  R := L.Recent(2);
  AssertEquals(2, Length(R));
  AssertEquals('b', R[0].Title);
  AssertEquals('c', R[1].Title);
  AssertEquals(3, Length(L.Recent(10)));
end;

procedure TLibraryTest.RemoveForgets;
begin
  L.Remove(L.OpenBook(FA, T1));
  AssertEquals(0, L.Count);
  AssertTrue(L.Dirty);
end;

procedure TLibraryTest.CorruptLibraryStartsEmpty;
begin
  L.Free;
  WriteFile(FLibFile, 'not json');
  L := TLibrary.Create(FLibFile);
  AssertTrue(L.LoadResult = jlCorrupt);
  AssertEquals(0, L.Count);
end;

procedure TLibraryTest.SaveIsSkippedWhenClean;
begin
  L.Save;
  AssertFalse(FileExists(FLibFile));
end;

procedure TLibraryTest.SaveFailureKeepsDirty;
var
  Raised: Boolean;
begin
  L.OpenBook(FA, T1);
  ForceDirectories(FLibFile + '.bak');
  WriteFile(FLibFile + '.bak' + PathDelim + 'x.txt', 'x');
  WriteFile(FLibFile, '{"version": 1, "books": []}');
  Raised := False;
  try
    L.Save;
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('save raised', Raised);
  AssertTrue(L.Dirty);
end;

procedure TLibraryTest.LastReadRoundTrips;
var
  Stamp: TDateTime;
begin
  Stamp := T1 + EncodeTime(21, 40, 5, 0);
  L.OpenBook(FA, Stamp);
  L.Save;
  L2 := TLibrary.Create(FLibFile);
  AssertTrue(Abs(L2.Recent(1)[0].LastRead - Stamp) < 1 / 86400 / 2);
end;

procedure TLibraryTest.BadRecordsAreSkippedOnLoad;
var
  Fp: string;
  B: TBookRecord;
begin
  Fp := TLibrary.FingerprintOf(FA);
  WriteFile(FLibFile,
    '{"version": 1, "extra": true, "books": [' +
    '{"fingerprint": "", "path": "x"},' +
    '{"fingerprint": "' + Fp + '", "path": "first", "position": 5, "textLength": 10,' +
    ' "lastRead": "garbage", "unknown": 1},' +
    '{"fingerprint": "' + Fp + '", "path": "second"},' +
    '{"fingerprint": "other", "position": "x", "textLength": 1e30, "encoding": 3},' +
    '"not an object", 7]}');
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertTrue(L.LoadResult = jlOk);
  AssertEquals(2, L.Count);
  AssertEquals('first', L.Recent(2)[0].Path);
  AssertTrue(L.Recent(2)[0].LastRead = 0);
  AssertEquals('other', L.Recent(2)[1].Fingerprint);
  AssertEquals(0, L.Recent(2)[1].Position);
  AssertEquals(0, L.Recent(2)[1].TextLength);
  AssertEquals('auto', L.Recent(2)[1].Encoding);
  B := L.OpenBook(FA, T1);
  AssertEquals(5, B.Position);
  AssertEquals(10, B.TextLength);
  AssertEquals(2, L.Count);
end;

procedure TLibraryTest.UnreadableLibraryIsNeverOverwritten;
var
  Lock: TFileStream;
  B: TBookRecord;
begin
  L.Free;
  L := nil;
  WriteFile(FLibFile,
    '{"version": 1, "books": [{"fingerprint": "1-abc", "path": "orig", "title": "orig"}]}');
  Lock := TFileStream.Create(FLibFile, fmOpenReadWrite or fmShareExclusive);
  try
    L := TLibrary.Create(FLibFile);
    if L.LoadResult = jlUnreadable then
    begin
      AssertEquals(0, L.Count);
      B := L.OpenBook(FA, T1);
      L.SetPlace(B, 5, 10, '');
      L.Save;
      AssertTrue(L.Dirty);
      FreeAndNil(Lock);
      L2 := TLibrary.Create(FLibFile);
      AssertEquals(1, L2.Count);
      AssertEquals('orig', L2.Recent(1)[0].Title);
      FreeAndNil(L2);
      // readable again: the next save merges instead of skipping for the whole run
      L.Save;
      AssertFalse('saved', L.Dirty);
      L2 := TLibrary.Create(FLibFile);
      AssertEquals('the record on disk and this run''s book', 2, L2.Count);
      AssertEquals('a', L2.Recent(2)[0].Title);
      AssertEquals(5, L2.Recent(2)[0].Position);
      AssertEquals('orig', L2.Recent(2)[1].Title);
    end;
  finally
    Lock.Free;
  end;
end;

function TLibraryTest.Reload: TLibrary;
begin
  Result := TLibrary.Create(FLibFile);
end;

function TLibraryTest.PositionIn(ALib: TLibrary; const ATitle: string): Integer;
var
  R: TBookRecords;
  I: Integer;
begin
  R := ALib.Recent(100);
  for I := 0 to High(R) do
    if R[I].Title = ATitle then
      Exit(R[I].Position);
  Result := -1;
end;

{ The reviewer's two-copies sequence: each copy reads its own book, both flush, both close. }
procedure TLibraryTest.TwoCopiesKeepBothBooks;
var
  A, B: TBookRecord;
  L3: TLibrary;
begin
  L2 := Reload;                        // the second copy starts with the same file
  A := L.OpenBook(FA, T1);  L.SetPlace(A, 5000, 20000, '');  L.Save;
  B := L2.OpenBook(FB, T2); L2.SetPlace(B, 700, 20000, '');  L2.Save;
  L.SetPlace(A, 9000, 20000, '');  L.Save;
  L2.SetPlace(B, 1200, 20000, ''); L2.Save;
  L3 := Reload;
  try
    AssertEquals('both books', 2, L3.Count);
    AssertEquals('a at its last place', 9000, PositionIn(L3, 'a'));
    AssertEquals('b at its last place', 1200, PositionIn(L3, 'b'));
  finally
    L3.Free;
  end;
end;

{ A book both copies know: the copy that did not move it must not put it back. }
procedure TLibraryTest.UntouchedBookIsNotRevertedByTheOtherCopy;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  L.SetPlace(L.OpenBook(FA, T1), 100, 20000, '');
  L.Save;
  L2 := Reload;
  A := L.Recent(1)[0];
  L.SetPlace(A, 9000, 20000, '');  L.Save;
  L2.SetPlace(L2.OpenBook(FB, T2), 700, 20000, '');  L2.Save;
  L3 := Reload;
  try
    AssertEquals(9000, PositionIn(L3, 'a'));
    AssertEquals(700, PositionIn(L3, 'b'));
  finally
    L3.Free;
  end;
  // and opening it in the copy that did not move it starts where the other left it
  AssertEquals(9000, L2.OpenBook(FA, T3).Position);
end;

procedure TLibraryTest.RemovedBookStaysRemoved;
var
  L3: TLibrary;
begin
  L.OpenBook(FA, T1);  L.OpenBook(FB, T1);  L.Save;
  L2 := Reload;
  L.Remove(L.Recent(2)[1]);   // a or b, both T1; whichever it is must stay gone
  L.Save;
  L2.SetPlace(L2.OpenBook(FC, T2), 3, 30, '');
  L2.Save;
  L3 := Reload;
  try
    AssertEquals('one removed, one kept, one added', 2, L3.Count);
    AssertEquals(L.Recent(1)[0].Title, L3.Recent(2)[1].Title);
    AssertEquals('c', L3.Recent(2)[0].Title);
  finally
    L3.Free;
  end;
end;

function TLibraryTest.Titled(ALib: TLibrary; const ATitle: string): TBookRecord;
var
  R: TBookRecords;
  I: Integer;
begin
  R := ALib.Recent(100);
  for I := 0 to High(R) do
    if R[I].Title = ATitle then
      Exit(R[I]);
  Result := nil;
end;

{ The ids of the bookmarks of the book ATitle in ALib, in Bookmarks order, comma-separated. }
function TLibraryTest.MarkIds(ALib: TLibrary; const ATitle: string): string;
var
  Book: TBookRecord;
  Marks: TBookmarks;
  I: Integer;
begin
  Book := Titled(ALib, ATitle);
  AssertNotNull('book ' + ATitle, Book);
  Marks := ALib.Bookmarks(Book);
  Result := '';
  for I := 0 to High(Marks) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Marks[I].Id;
  end;
end;

{ A library under AId holding the book a (fingerprint 1-aa, position 1) with AMarks. }
procedure TLibraryTest.WriteMarkedLibrary(const AId: string; const AMarks: array of string);
begin
  WriteLibrary(2, AId, [MarkedBookJson('1-aa', 'pa', 'a', 1, AMarks)]);
end;

{ S1: copy 1 read a, moved on to b; copy 2 then read a further. Copy 1's next save must
  not put a back, and copy 1 reopening a starts where copy 2 left it. }
procedure TLibraryTest.OtherCopysLaterPositionWins;
var
  B: TBookRecord;
  L3: TLibrary;
begin
  L.SetPlace(L.OpenBook(FA, T1), 5000, 20000, '');
  B := L.OpenBook(FB, T2);
  L.Save;
  L2 := Reload;
  AssertEquals('copy 2 sees copy 1''s place', 5000, L2.OpenBook(FA, T3).Position);
  L2.SetPlace(Titled(L2, 'a'), 9000, 20000, '');
  L2.Save;
  L.SetPlace(B, 700, 20000, '');
  L.Save;
  L3 := Reload;
  try
    AssertEquals('a as copy 2 left it', 9000, PositionIn(L3, 'a'));
    AssertEquals('b as copy 1 left it', 700, PositionIn(L3, 'b'));
  finally
    L3.Free;
  end;
  AssertEquals('copy 1''s own record of a follows the file', 9000, Titled(L, 'a').Position);
  AssertEquals('and reopening it starts there', 9000, L.OpenBook(FA, T3 + 1).Position);
end;

{ S2: a book copy 1 opened earlier is removed in copy 2. }
procedure TLibraryTest.BookRemovedElsewhereStaysRemoved;
var
  L3: TLibrary;
begin
  L.SetPlace(L.OpenBook(FA, T1), 300, 20000, '');
  L.Save;
  L2 := Reload;
  L2.Remove(Titled(L2, 'a'));
  L2.Save;
  L.SetPlace(L.OpenBook(FB, T2), 5, 20000, '');
  L.Save;
  L3 := Reload;
  try
    AssertNull('not written back', Titled(L3, 'a'));
    AssertEquals(1, L3.Count);
  finally
    L3.Free;
  end;
  AssertNull('gone from copy 1''s list too', Titled(L, 'a'));
  AssertEquals(1, L.Count);
end;

{ The periodic flush of a book that is open but not being read stores the same place
  again: that is no change and must not overwrite another copy's newer place. }
procedure TLibraryTest.SamePositionDoesNotTouch;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 5000, 20000, '');
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 9000, 20000, '');
  L2.Save;
  L.SetPlace(A, 5000, 20000, '');
  L.Save;
  L3 := Reload;
  try
    AssertEquals(9000, PositionIn(L3, 'a'));
  finally
    L3.Free;
  end;
end;

{ The book being read is kept, and written back, even when another copy removed it. }
procedure TLibraryTest.BookBeingReadSurvivesRemovalElsewhere;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.Reading := A;
  L.Save;
  L2 := Reload;
  L2.Remove(Titled(L2, 'a'));
  L2.SetPlace(L2.OpenBook(FB, T2), 5, 20000, '');
  L2.Save;
  L.SetPlace(L.OpenBook(FC, T3), 1, 30, '');   // a read of the file while a is open
  L.Save;
  AssertSame('still in memory', A, Titled(L, 'a'));
  L3 := Reload;
  try
    AssertTrue('written back', Titled(L3, 'a') <> nil);
    AssertEquals('b, c and a', 3, L3.Count);
  finally
    L3.Free;
  end;
end;

procedure TLibraryTest.WritesFormatVersion2;
var
  Root: TJSONObject;
  Id: string;
  I: Integer;
begin
  L.OpenBook(FA, T1);
  L.Save;
  AssertTrue(LoadJsonObject(FLibFile, Root) = jlOk);
  try
    AssertEquals('version', 2, Root.Integers['version']);
    Id := Root.Strings['libraryId'];
  finally
    Root.Free;
  end;
  AssertEquals('32 digits (' + Id + ')', 32, Length(Id));
  for I := 1 to Length(Id) do
    AssertTrue('lower-case hex (' + Id + ')', Id[I] in ['0'..'9', 'a'..'f']);
end;

procedure TLibraryTest.ReadsVersion1Files;
var
  One, Two: TBookRecord;
  Root: TJSONObject;
begin
  WriteFile(FLibFile, '{"version": 1, "books": [' +
    '{"fingerprint": "1-aa", "path": "p1", "title": "one", "position": 5, "textLength": 50,' +
    ' "encoding": "gbk", "lastRead": "2025-03-04T05:06:07"},' +
    '{"fingerprint": "2-bb", "path": "p2", "title": "two", "position": 7, "textLength": 70,' +
    ' "encoding": "auto", "lastRead": "2025-03-05T06:07:08"}]}');
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertTrue(L.LoadResult = jlOk);
  AssertFalse(L.NewerFormat);
  AssertEquals(2, L.Count);
  One := Titled(L, 'one');
  AssertNotNull(One);
  AssertEquals('1-aa', One.Fingerprint);
  AssertEquals('p1', One.Path);
  AssertEquals(5, One.Position);
  AssertEquals(50, One.TextLength);
  AssertEquals('gbk', One.Encoding);
  AssertTrue(Abs(One.LastRead - (EncodeDate(2025, 3, 4) + EncodeTime(5, 6, 7, 0))) < 1 / 86400 / 2);
  Two := Titled(L, 'two');
  AssertNotNull(Two);
  AssertEquals('2-bb', Two.Fingerprint);
  AssertEquals('p2', Two.Path);
  AssertEquals(7, Two.Position);
  AssertEquals(70, Two.TextLength);
  AssertEquals('auto', Two.Encoding);
  AssertTrue(Abs(Two.LastRead - (EncodeDate(2025, 3, 5) + EncodeTime(6, 7, 8, 0))) < 1 / 86400 / 2);
  L.SetPlace(One, 6, 50, '');
  L.Save;
  AssertFalse('saved', L.Dirty);
  AssertTrue(LoadJsonObject(FLibFile, Root) = jlOk);
  try
    AssertEquals('version', 2, Root.Integers['version']);
  finally
    Root.Free;
  end;
  L2 := Reload;
  AssertEquals(2, L2.Count);
  AssertEquals(6, PositionIn(L2, 'one'));
  AssertEquals(7, PositionIn(L2, 'two'));
end;

{ A newer build wrote the file: this one reads what it understands and writes nothing,
  whether it saw the new format at Create or only at a later read. }
procedure TLibraryTest.NewerFormatIsNeverOverwritten;
var
  Before: RawByteString;
begin
  L2 := Reload;
  L2.SetPlace(L2.OpenBook(FB, T1), 3, 1000, '');   // a change waiting for the next save
  WriteLibrary(3, IdX, [BookJson(TLibrary.FingerprintOf(FA), FA, 'a', 5, Stamp1)]);
  Before := FileText(FLibFile);
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertTrue('newer', L.NewerFormat);
  AssertEquals('its records are read', 1, L.Count);
  L.SetPlace(Titled(L, 'a'), 9, 1000, '');
  L.Save;
  AssertTrue('the file is untouched', Before = FileText(FLibFile));
  AssertTrue('the change is kept', L.Dirty);
  AssertEquals('not a skipped save', 0, L.SkippedSaves);
  L2.Save;
  AssertTrue('seen by the read in Save', L2.NewerFormat);
  AssertTrue('still untouched', Before = FileText(FLibFile));
  AssertTrue(L2.Dirty);
end;

{ Another copy found the file damaged and wrote a new library from its own records: what
  this copy has and the new file lacks was not removed by anyone. }
procedure TLibraryTest.RebuiltLibraryDoesNotDropBooks;
begin
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertEquals(2, L.Count);
  WriteLibrary(2, IdY, [BookJson('3-cc', 'pc', 'c', 3, Stamp2)]);
  L.Reload;
  AssertEquals('a, b and c', 3, L.Count);
  AssertNotNull('a kept', Titled(L, 'a'));
  AssertNotNull('b kept', Titled(L, 'b'));
  AssertNotNull('c added', Titled(L, 'c'));
  L.SetPlace(Titled(L, 'c'), 30, 1000, '');
  L.Save;
  L2 := Reload;
  AssertEquals('all three written', 3, L2.Count);
  AssertEquals(1, PositionIn(L2, 'a'));
  AssertEquals(2, PositionIn(L2, 'b'));
  AssertEquals(30, PositionIn(L2, 'c'));
  AssertEquals('under the rebuilt library''s id', IdY, LibraryIdOnDisk);
end;

procedure TLibraryTest.RemovedElsewhereStillDropsWithTheSameId;
begin
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1)]);   // another copy removed b
  L.Reload;
  AssertEquals(1, L.Count);
  AssertNull('b goes', Titled(L, 'b'));
  AssertNotNull(Titled(L, 'a'));
end;

procedure TLibraryTest.CorruptMidRunCountsASetAside;
begin
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertEquals('none yet', 0, L.SetAsideCount);
  WriteFile(FLibFile, '{{{');
  L.SetPlace(Titled(L, 'a'), 9, 1000, '');
  L.Save;
  AssertEquals('one set aside', 1, L.SetAsideCount);
  AssertFalse('saved', L.Dirty);
  L2 := Reload;
  AssertTrue('valid again', L2.LoadResult = jlOk);
  AssertEquals('all of this copy''s books', 2, L2.Count);
  AssertEquals(9, PositionIn(L2, 'a'));
  AssertEquals(2, PositionIn(L2, 'b'));
  AssertTrue('a new library: other copies keep what it lacks', LibraryIdOnDisk <> IdX);
  // the read at Create is LoadResult's to report
  FreeAndNil(L2);
  WriteFile(FLibFile, '{{{');
  L2 := Reload;
  AssertTrue(L2.LoadResult = jlCorrupt);
  AssertEquals('not counted', 0, L2.SetAsideCount);
end;

{ Final review I1: a read that is not part of a save finds the file damaged and sets it
  aside. Memory still holds the library, so it is dirty and the next save writes it back:
  the same outcome as damage found by a save. }
procedure TLibraryTest.CorruptFileFoundByAReloadIsRewritten;
var
  A: TBookRecord;
  Id: string;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 5, 1000, 'text');
  Id := L.AddBookmark(A, 7, 1000, 'text', T1);
  L.SetPlace(L.OpenBook(FB, T2), 3, 1000, '');
  L.Save;
  AssertFalse(L.Dirty);
  WriteFile(FLibFile, '{{{');
  L.Reload;
  AssertEquals('set aside', 1, L.SetAsideCount);
  AssertTrue('memory is to be written back', L.Dirty);
  AssertEquals('nothing dropped', 2, L.Count);
  L.Save;
  AssertFalse('saved', L.Dirty);
  L2 := Reload;
  AssertTrue('valid again', L2.LoadResult = jlOk);
  AssertEquals('every book', 2, L2.Count);
  AssertEquals(5, PositionIn(L2, 'a'));
  AssertEquals(3, PositionIn(L2, 'b'));
  AssertEquals('the bookmark', Id, MarkIds(L2, 'a'));
end;

{ The same for a file deleted while this copy idles: recreated as one deleted while
  reading would be by the next save of the place. A read with nothing in memory has
  nothing to write back. }
procedure TLibraryTest.MissingFileFoundByAReloadIsRewritten;
var
  A: TBookRecord;
  Id: string;
begin
  L.Reload;
  AssertFalse('nothing in memory, nothing to write', L.Dirty);
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 5, 1000, 'text');
  Id := L.AddBookmark(A, 7, 1000, 'text', T1);
  L.SetPlace(L.OpenBook(FB, T2), 3, 1000, '');
  L.Save;
  AssertFalse(L.Dirty);
  AssertTrue(DeleteFile(FLibFile));
  L.Reload;
  AssertEquals('nothing set aside', 0, L.SetAsideCount);
  AssertTrue('memory is to be written back', L.Dirty);
  L.Save;
  AssertFalse('saved', L.Dirty);
  AssertTrue('recreated', FileExists(FLibFile));
  L2 := Reload;
  AssertTrue(L2.LoadResult = jlOk);
  AssertEquals('every book', 2, L2.Count);
  AssertEquals(5, PositionIn(L2, 'a'));
  AssertEquals(3, PositionIn(L2, 'b'));
  AssertEquals('the bookmark', Id, MarkIds(L2, 'a'));
end;

procedure TLibraryTest.ReloadPicksUpAnotherCopysPosition;
var
  Before: RawByteString;
begin
  L.SetPlace(L.OpenBook(FA, T1), 100, 1000, '');
  L.OpenBook(FB, T2);
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 700, 1000, '');
  L2.Save;
  L.SetPlace(Titled(L, 'b'), 50, 1000, '');   // a change of this copy's, not yet saved
  AssertEquals('before the reload', 100, Titled(L, 'a').Position);
  Before := FileText(FLibFile);
  L.Reload;
  AssertEquals('the other copy''s place', 700, Titled(L, 'a').Position);
  AssertEquals('this copy''s change stays', 50, Titled(L, 'b').Position);
  AssertTrue('nothing written', Before = FileText(FLibFile));
  AssertTrue(L.Dirty);
end;

{ Two records of one path (an edited file adopted twice by different copies): opening the
  edited file again adopts the one read last. }
procedure TLibraryTest.FindPathPrefersTheNewest;
var
  B: TBookRecord;
begin
  WriteLibrary(2, IdX, [BookJson('1-old', FA, 'a', 5, Stamp1),
    BookJson('2-new', FA, 'a', 9, Stamp2)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  B := L.OpenBook(FA, T1);
  AssertEquals('the newer record', 9, B.Position);
  AssertEquals(TLibrary.FingerprintOf(FA), B.Fingerprint);
  AssertEquals('the older one stays', 2, L.Count);
end;

{ Another copy set the file aside and nobody wrote it; later a copy writes a library
  without this copy's books. The read that found the file missing must not make this copy
  forget the id it knew, or the rebuild goes unseen and its books are dropped. }
procedure TLibraryTest.RebuildAfterAMissingReadIsStillSeen;
begin
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertTrue(DeleteFile(FLibFile));
  L.Reload;
  AssertEquals('a missing file drops nothing', 2, L.Count);
  WriteLibrary(2, IdY, [BookJson('3-cc', 'pc', 'c', 3, Stamp2)]);
  L.Reload;
  AssertEquals('a, b and c', 3, L.Count);
  AssertNotNull('a kept', Titled(L, 'a'));
  AssertNotNull('b kept', Titled(L, 'b'));
  AssertNotNull('c added', Titled(L, 'c'));
  L.Save;
  L2 := Reload;
  AssertEquals('written back', 3, L2.Count);
  AssertEquals('under the rebuilt library''s id', IdY, LibraryIdOnDisk);
end;

{ A copy of an older build wrote the file without an id; then another copy rebuilt it. }
procedure TLibraryTest.RebuildAfterAnIdlessReadIsStillSeen;
begin
  WriteLibrary(2, IdX, [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  WriteLibrary(1, '', [BookJson('1-aa', 'pa', 'a', 1, Stamp1),
    BookJson('2-bb', 'pb', 'b', 2, Stamp1)]);
  L.Reload;
  AssertEquals(2, L.Count);
  WriteLibrary(2, IdY, [BookJson('3-cc', 'pc', 'c', 3, Stamp2)]);
  L.Reload;
  AssertEquals('a, b and c', 3, L.Count);
  AssertNotNull('a kept', Titled(L, 'a'));
  AssertNotNull('b kept', Titled(L, 'b'));
  AssertNotNull('c added', Titled(L, 'c'));
  L.Save;
  L2 := Reload;
  AssertEquals('written back', 3, L2.Count);
  AssertEquals('under the rebuilt library''s id', IdY, LibraryIdOnDisk);
end;

procedure TLibraryTest.BookmarksRoundTrip;
var
  B: TBookRecord;
  Id1, Id2: string;
  Marks: TBookmarks;
  Stamp: TDateTime;

  procedure CheckId(const AId: string);
  var
    K: Integer;
  begin
    AssertEquals('length of ' + AId, 17, Length(AId));
    AssertEquals('m', AId[1]);
    for K := 2 to Length(AId) do
      AssertTrue('lower-case hex (' + AId + ')', AId[K] in ['0'..'9', 'a'..'f']);
  end;

begin
  Stamp := T1 + EncodeTime(10, 20, 30, 400);
  B := L.OpenBook(FA, T1);
  Id1 := L.AddBookmark(B, 500, 1000, '第五百', Stamp);
  Id2 := L.AddBookmark(B, 100, 1000, 'one hundred', Stamp + 1);
  CheckId(Id1);
  CheckId(Id2);
  AssertTrue('distinct ids', Id1 <> Id2);
  AssertEquals('sorted by position', Id2 + ',' + Id1, MarkIds(L, 'a'));
  L.Save;
  L2 := Reload;
  Marks := L2.Bookmarks(Titled(L2, 'a'));
  AssertEquals(2, Length(Marks));
  AssertEquals(Id2, Marks[0].Id);
  AssertEquals(100, Marks[0].Position);
  AssertEquals(1000, Marks[0].TextLength);
  AssertEquals('one hundred', Marks[0].Excerpt);
  AssertEquals('', Marks[0].Name);
  AssertTrue('created, to the second',
    Abs(Marks[0].Created - (T1 + 1 + EncodeTime(10, 20, 30, 0))) < 1 / 86400 / 2);
  AssertEquals(Id1, Marks[1].Id);
  AssertEquals(500, Marks[1].Position);
  AssertEquals(1000, Marks[1].TextLength);
  AssertEquals('第五百', Marks[1].Excerpt);
  AssertEquals('', Marks[1].Name);
  AssertTrue(Abs(Marks[1].Created - (T1 + EncodeTime(10, 20, 30, 0))) < 1 / 86400 / 2);
end;

procedure TLibraryTest.DuplicateBookmarkIsRefused;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  AssertTrue(L.AddBookmark(B, 100, 1000, 'x', T1) <> '');
  AssertEquals('', L.AddBookmark(B, 100, 1000, 'x', T2));
  AssertEquals(1, Length(L.Bookmarks(B)));
end;

{ Ruling R5a: the library compares only bookmarks stored in a text of the same length. Where
  a bookmark of another text lies now is the session's to judge (it relocates by excerpt). }
procedure TLibraryTest.DuplicateCheckIsPerText;
var
  B: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  AssertTrue(L.AddBookmark(B, 100, 1000, 'x', T1) <> '');
  AssertEquals('the same place in the same text', '', L.AddBookmark(B, 100, 1000, 'x', T2));
  AssertEquals(1, Length(L.Bookmarks(B)));
  AssertTrue('the scaled place in a longer text', L.AddBookmark(B, 200, 2000, 'y', T2) <> '');
  AssertEquals(2, Length(L.Bookmarks(B)));
end;

procedure TLibraryTest.RenameAndRemoveBookmark;
var
  B: TBookRecord;
  Id, Other: string;
  Marks: TBookmarks;
begin
  B := L.OpenBook(FA, T1);
  Id := L.AddBookmark(B, 100, 1000, 'x', T1);
  Other := L.AddBookmark(B, 300, 1000, 'z', T1);
  L.Save;
  AssertTrue(L.RenameBookmark(B, Id, 'Chapter one'));
  AssertTrue(L.Dirty);
  AssertFalse('unknown id', L.RenameBookmark(B, 'mffffffffffffffff', 'n'));
  L.Save;
  L2 := Reload;
  Marks := L2.Bookmarks(Titled(L2, 'a'));
  AssertEquals(2, Length(Marks));
  AssertEquals(Id, Marks[0].Id);
  AssertEquals('Chapter one', Marks[0].Name);
  AssertEquals('x', Marks[0].Excerpt);
  AssertEquals('', Marks[1].Name);
  FreeAndNil(L2);
  AssertTrue(L.RemoveBookmark(B, Id));
  AssertTrue(L.Dirty);
  AssertEquals(Other, MarkIds(L, 'a'));
  AssertFalse('already gone', L.RemoveBookmark(B, Id));
  AssertFalse('unknown id', L.RemoveBookmark(B, 'mffffffffffffffff'));
  L.Save;
  L2 := Reload;
  AssertEquals(Other, MarkIds(L2, 'a'));
end;

{ Adding a bookmark to a book another copy has moved on in: the other copy's place stays. }
procedure TLibraryTest.BookmarkChangesDoNotTouchThePlace;
var
  A: TBookRecord;
  Id: string;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 100, 20000, '');
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 5000, 20000, '');
  L2.Save;
  Id := L.AddBookmark(A, 300, 20000, 'x', T2);
  AssertTrue(L.Dirty);
  L.Save;
  AssertFalse('saved', L.Dirty);
  L3 := Reload;
  try
    AssertEquals('the other copy''s place', 5000, PositionIn(L3, 'a'));
    AssertEquals('this copy''s bookmark', Id, MarkIds(L3, 'a'));
  finally
    L3.Free;
  end;
  AssertEquals('this copy''s record follows the file', 5000, A.Position);
end;

procedure TLibraryTest.BookmarksFromTwoCopiesMerge;
var
  IdA, IdB: string;
  L3: TLibrary;
begin
  L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  IdA := L.AddBookmark(Titled(L, 'a'), 100, 1000, 'x', T2);
  L.Save;
  IdB := L2.AddBookmark(Titled(L2, 'a'), 500, 1000, 'y', T2);
  L2.Save;
  L3 := Reload;
  try
    AssertEquals('both in the file', IdA + ',' + IdB, MarkIds(L3, 'a'));
  finally
    L3.Free;
  end;
  AssertEquals('the second copy has the first''s', IdA + ',' + IdB, MarkIds(L2, 'a'));
  L.Reload;
  AssertEquals('and the first the second''s', IdA + ',' + IdB, MarkIds(L, 'a'));
  // saved, a bookmark of the first copy's follows the file again
  AssertTrue(L2.RemoveBookmark(Titled(L2, 'a'), IdA));
  L2.Save;
  L.Reload;
  AssertEquals('removed by the second copy', IdB, MarkIds(L, 'a'));
end;

{ The book being read survives its removal elsewhere with its bookmarks, even when another
  copy then opens it again as a new book. }
procedure TLibraryTest.BookBeingReadKeepsItsBookmarks;
var
  A: TBookRecord;
  Id: string;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.Reading := A;
  L.SetPlace(A, 400, 1000, '');
  Id := L.AddBookmark(A, 100, 1000, 'x', T1);
  L.Save;
  L2 := Reload;
  L2.Remove(Titled(L2, 'a'));
  L2.Save;
  L.Reload;
  AssertEquals('kept with the book', Id, MarkIds(L, 'a'));
  L2.OpenBook(FA, T2);   // a new record, without the bookmark, at place 0
  L2.Save;
  L.Reload;
  AssertEquals('not dropped by the new record', Id, MarkIds(L, 'a'));
  AssertEquals('the kept record''s place too', 400, A.Position);
  L.Save;
  L3 := Reload;
  try
    AssertEquals('written back', Id, MarkIds(L3, 'a'));
    AssertEquals(400, PositionIn(L3, 'a'));
  finally
    L3.Free;
  end;
end;

procedure TLibraryTest.BookmarkRemovedElsewhereStaysRemoved;
var
  L3: TLibrary;
begin
  WriteMarkedLibrary(IdX, [MarkJson(M1, 100), MarkJson(M2, 200)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  L2 := Reload;
  AssertEquals(M1 + ',' + M2, MarkIds(L, 'a'));
  AssertTrue(L2.RemoveBookmark(Titled(L2, 'a'), M1));
  L2.Save;
  L.SetPlace(Titled(L, 'a'), 7, 1000, '');   // another change, to the same book
  L.Save;
  L3 := Reload;
  try
    AssertEquals('not written back', M2, MarkIds(L3, 'a'));
    AssertEquals('this copy''s place', 7, PositionIn(L3, 'a'));
  finally
    L3.Free;
  end;
  AssertEquals('gone from this copy too', M2, MarkIds(L, 'a'));
end;

procedure TLibraryTest.BookmarkRemovedHereIsNotRevived;
var
  L3: TLibrary;
begin
  WriteMarkedLibrary(IdX, [MarkJson(M1, 100), MarkJson(M2, 200)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  L2 := Reload;
  AssertTrue(L.RemoveBookmark(Titled(L, 'a'), M1));
  L2.SetPlace(Titled(L2, 'a'), 9, 1000, '');   // m1 unchanged in this copy
  L2.Save;
  L.Reload;
  AssertEquals('a read does not bring it back', M2, MarkIds(L, 'a'));
  AssertTrue('the removal is still to be saved', L.Dirty);
  L.Save;
  L3 := Reload;
  try
    AssertEquals('removed from the file', M2, MarkIds(L3, 'a'));
    AssertEquals('the other copy''s place', 9, PositionIn(L3, 'a'));
  finally
    L3.Free;
  end;
  AssertEquals(M2, MarkIds(L, 'a'));
  L2.Reload;
  AssertEquals('gone from the other copy at its next read', M2, MarkIds(L2, 'a'));
end;

{ Another copy rebuilt the library from its own records, which lack one of this copy's
  bookmarks: nobody removed it. }
procedure TLibraryTest.RebuiltLibraryKeepsBookmarks;
begin
  WriteMarkedLibrary(IdX, [MarkJson(M1, 100), MarkJson(M2, 200)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  WriteMarkedLibrary(IdY, [MarkJson(M1, 100)]);
  L.Reload;
  AssertEquals('none dropped', M1 + ',' + M2, MarkIds(L, 'a'));
  AssertTrue('to be written back', L.Dirty);
  L.Reload;   // the same id again, the file still without m2
  AssertEquals('still kept', M1 + ',' + M2, MarkIds(L, 'a'));
  L.Save;
  L2 := Reload;
  AssertEquals('both written', M1 + ',' + M2, MarkIds(L2, 'a'));
  AssertEquals('under the rebuilt library''s id', IdY, LibraryIdOnDisk);
end;

procedure TLibraryTest.TocPatternReadingTimeAndExcerptRoundTrip;
var
  B, R: TBookRecord;
begin
  B := L.OpenBook(FA, T1);
  L.SetTocPattern(B, '^Part');
  L.AddReadingTime(B, 30);
  L.AddReadingTime(B, 15);
  L.SetPlace(B, 12, 1000, 'abc');
  AssertEquals(45, B.ReadSeconds);
  L.Save;
  L2 := Reload;
  R := Titled(L2, 'a');
  AssertNotNull(R);
  AssertEquals('^Part', R.TocPattern);
  AssertEquals(45, R.ReadSeconds);
  AssertEquals('abc', R.PlaceExcerpt);
  AssertEquals(12, R.Position);
  AssertEquals(1000, R.TextLength);
end;

procedure TLibraryTest.Version1RecordsHaveDefaults;
var
  B: TBookRecord;
begin
  WriteLibrary(1, '', [BookJson('1-aa', 'pa', 'a', 5, Stamp1)]);
  L.Free;
  L := TLibrary.Create(FLibFile);
  B := Titled(L, 'a');
  AssertNotNull(B);
  AssertEquals(0, Length(L.Bookmarks(B)));
  AssertEquals('', B.TocPattern);
  AssertEquals(0, B.ReadSeconds);
  AssertEquals('', B.PlaceExcerpt);
end;

{ As SamePositionDoesNotTouch: storing what is already stored is no change. }
procedure TLibraryTest.SameValuesDoNotDirty;
var
  B: TBookRecord;
  Id: string;
begin
  B := L.OpenBook(FA, T1);
  L.SetPlace(B, 5, 1000, 'abc');
  L.SetTocPattern(B, '^Part');
  Id := L.AddBookmark(B, 100, 1000, 'x', T1);
  L.RenameBookmark(B, Id, 'n');
  L.Save;
  AssertFalse(L.Dirty);
  L.SetTocPattern(B, '^Part');
  L.SetPlace(B, 5, 1000, 'abc');
  AssertTrue(L.RenameBookmark(B, Id, 'n'));
  L.AddReadingTime(B, 0);
  AssertFalse('nothing changed', L.Dirty);
  L.SetPlace(B, 5, 1000, 'abd');
  AssertTrue('the excerpt alone is a change', L.Dirty);
end;

procedure TLibraryTest.BadBookmarksAreSkippedOnLoad;
var
  Marks: TBookmarks;
begin
  WriteLibrary(2, IdX, [
    MarkedBookJson('1-aa', 'pa', 'a', 1, ['7', '"x"', '{"position": 5}',
      '{"id": "", "position": 6}', MarkJson(M1, 100), '{"id": "' + M1 + '", "position": 900}',
      '{"id": "' + M2 + '", "position": "x", "textLength": -5, "name": 3, "created": "bad"}']),
    '{"fingerprint": "2-bb", "path": "pb", "title": "b", "bookmarks": {"id": "' + M1 + '"}}']);
  L.Free;
  L := TLibrary.Create(FLibFile);
  AssertTrue(L.LoadResult = jlOk);
  Marks := L.Bookmarks(Titled(L, 'a'));
  AssertEquals(2, Length(Marks));
  AssertEquals(M2, Marks[0].Id);
  AssertEquals(0, Marks[0].Position);
  AssertEquals(0, Marks[0].TextLength);
  AssertEquals('', Marks[0].Name);
  AssertEquals('', Marks[0].Excerpt);
  AssertTrue(Marks[0].Created = 0);
  AssertEquals(M1, Marks[1].Id);
  AssertEquals('the first of two with one id', 100, Marks[1].Position);
  AssertEquals('text', Marks[1].Excerpt);
  AssertEquals('not an array', 0, Length(L.Bookmarks(Titled(L, 'b'))));
end;

{ Every process starts drawing from RandSeed 0, so ids drawn from Random would repeat in
  every running copy. Putting the generator back at its start before each add stands in
  for two processes (assigning RandSeed reseeds it at the next draw, unless the value is
  the one RandSeed holds after a draw). }
procedure TLibraryTest.BookmarkIdsDoNotRepeatAcrossCopies;
var
  IdA, IdB: string;
  Marks: TBookmarks;
  L3: TLibrary;
begin
  L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  RandSeed := 0;
  IdA := L.AddBookmark(Titled(L, 'a'), 100, 1000, 'x', T2);
  RandSeed := 0;
  IdB := L2.AddBookmark(Titled(L2, 'a'), 500, 1000, 'y', T2);
  L.Save;
  L2.Save;
  L3 := Reload;
  try
    Marks := L3.Bookmarks(Titled(L3, 'a'));
    AssertEquals('both kept', 2, Length(Marks));
    AssertEquals(100, Marks[0].Position);
    AssertEquals(500, Marks[1].Position);
  finally
    L3.Free;
  end;
  AssertTrue('distinct ids', IdA <> IdB);
end;

procedure TLibraryTest.TwoCopiesAddTheirReadingTime;
var
  L3: TLibrary;
begin
  L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  L.AddReadingTime(Titled(L, 'a'), 30);
  L.Save;
  L2.AddReadingTime(Titled(L2, 'a'), 15);
  L2.Save;
  L3 := Reload;
  try
    AssertEquals('the sum', 45, Titled(L3, 'a').ReadSeconds);
  finally
    L3.Free;
  end;
  AssertEquals('the second copy sees the sum', 45, Titled(L2, 'a').ReadSeconds);
  L.Reload;
  AssertEquals('the first after a reload', 45, Titled(L, 'a').ReadSeconds);
  // saved time is not added a second time
  L.AddReadingTime(Titled(L, 'a'), 5);
  L.Save;
  L3 := Reload;
  try
    AssertEquals(50, Titled(L3, 'a').ReadSeconds);
  finally
    L3.Free;
  end;
end;

{ As BookmarkChangesDoNotTouchThePlace: accruing time never writes this copy's old place. }
procedure TLibraryTest.ReadingTimeDoesNotTouchThePlace;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 100, 20000, '');
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 5000, 20000, '');
  L2.Save;
  L.AddReadingTime(A, 10);
  AssertTrue(L.Dirty);
  L.Save;
  AssertFalse('saved', L.Dirty);
  L3 := Reload;
  try
    AssertEquals('the other copy''s place', 5000, PositionIn(L3, 'a'));
    AssertEquals('this copy''s time', 10, Titled(L3, 'a').ReadSeconds);
  finally
    L3.Free;
  end;
  AssertEquals('this copy''s record follows the file', 5000, A.Position);
end;

{ Time not yet written stays to be written: a failed save neither loses nor doubles it. }
procedure TLibraryTest.ReadingTimeSurvivesAFailedSave;
var
  A: TBookRecord;
  Raised: Boolean;
begin
  A := L.OpenBook(FA, T1);
  L.AddReadingTime(A, 10);
  L.Save;
  L.AddReadingTime(A, 20);
  ForceDirectories(FLibFile + '.bak');
  WriteFile(FLibFile + '.bak' + PathDelim + 'x.txt', 'x');
  Raised := False;
  try
    L.Save;
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('save raised', Raised);
  AssertEquals('still counted', 30, A.ReadSeconds);
  AssertTrue(DeleteFile(FLibFile + '.bak' + PathDelim + 'x.txt'));
  AssertTrue(RemoveDir(FLibFile + '.bak'));
  L.Reload;
  AssertEquals('kept across a read', 30, A.ReadSeconds);
  L.Save;
  AssertFalse('saved', L.Dirty);
  L2 := Reload;
  AssertEquals('written once', 30, Titled(L2, 'a').ReadSeconds);
end;

{ Ruling R5b: the place (position, text length, excerpt) and the book's other details merge
  separately, so changing a detail never writes this copy's old place. }
procedure TLibraryTest.SetTocPatternKeepsAnotherCopysPlace;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 100, 20000, 'here');
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 5000, 20000, 'there');
  L2.Save;
  L.SetTocPattern(A, '^w');
  L.Save;
  L3 := Reload;
  try
    AssertEquals('the other copy''s place', 5000, PositionIn(L3, 'a'));
    AssertEquals('and its excerpt', 'there', Titled(L3, 'a').PlaceExcerpt);
    AssertEquals('this copy''s rule', '^w', Titled(L3, 'a').TocPattern);
  finally
    L3.Free;
  end;
  AssertEquals('this copy''s record follows the file', 5000, A.Position);
end;

procedure TLibraryTest.SetEncodingKeepsAnotherCopysPlace;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.SetPlace(A, 100, 20000, '');
  L.Save;
  L2 := Reload;
  L2.SetPlace(Titled(L2, 'a'), 5000, 20000, '');
  L2.Save;
  L.SetEncoding(A, 'gbk');
  L.Save;
  L3 := Reload;
  try
    AssertEquals('the other copy''s place', 5000, PositionIn(L3, 'a'));
    AssertEquals('this copy''s encoding', 'gbk', Titled(L3, 'a').Encoding);
  finally
    L3.Free;
  end;
  AssertEquals('this copy''s record follows the file', 5000, A.Position);
end;

procedure TLibraryTest.PlaceChangeKeepsAnotherCopysEncoding;
var
  A: TBookRecord;
  L3: TLibrary;
begin
  A := L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  L2.SetEncoding(Titled(L2, 'a'), 'gbk');
  L2.SetTocPattern(Titled(L2, 'a'), '^Part');
  L2.Save;
  L.SetPlace(A, 700, 20000, '');
  L.Save;
  L3 := Reload;
  try
    AssertEquals('this copy''s place', 700, PositionIn(L3, 'a'));
    AssertEquals('the other copy''s encoding', 'gbk', Titled(L3, 'a').Encoding);
    AssertEquals('and rule', '^Part', Titled(L3, 'a').TocPattern);
  finally
    L3.Free;
  end;
  AssertEquals('this copy''s record follows the file', 'gbk', A.Encoding);
end;

{ Another copy is saving: this one waits for it to end, then writes. }
procedure TLibraryTest.SaveWaitsForTheLock;
var
  Lock: TFileLock;
  Releaser: TLockReleaser;
  Start, Took: QWord;
begin
  L.SetPlace(L.OpenBook(FA, T1), 42, 1000, '');
  AssertTrue('the other copy has the lock', TFileLock.Acquire(FLibFile, 100, Lock));
  Releaser := TLockReleaser.Create(Lock, 300);
  try
    Start := GetTickCount64;
    L.Save;
    Took := GetTickCount64 - Start;
  finally
    Releaser.WaitFor;
    Releaser.Free;
  end;
  AssertTrue('waited (' + IntToStr(Took) + ' ms)', Took >= 200);
  AssertFalse('written', L.Dirty);
  AssertEquals('not skipped', 0, L.SkippedSaves);
  L2 := Reload;
  AssertEquals(42, PositionIn(L2, 'a'));
end;

{ Another copy holds the lock past the wait: nothing is written, the change waits for a
  later save, and the skips are counted until a save writes. }
procedure TLibraryTest.SaveSkipsWhenLocked;
var
  Lock: TFileLock;
  Before: RawByteString;
begin
  L.SetPlace(L.OpenBook(FA, T1), 5, 1000, '');
  L.Save;
  L.SetPlace(Titled(L, 'a'), 9, 1000, '');
  Before := FileText(FLibFile);
  AssertTrue('the other copy has the lock', TFileLock.Acquire(FLibFile, 100, Lock));
  try
    L.Save;
    AssertTrue('nothing written', Before = FileText(FLibFile));
    AssertTrue('the change is kept', L.Dirty);
    AssertEquals('skipped once', 1, L.SkippedSaves);
    L.Save;
    AssertEquals('twice in a row', 2, L.SkippedSaves);
  finally
    Lock.Free;
  end;
  L.Save;
  AssertFalse('written', L.Dirty);
  AssertEquals('a save that writes ends the run', 0, L.SkippedSaves);
  L2 := Reload;
  AssertEquals(9, PositionIn(L2, 'a'));
end;

procedure TLibraryTest.UnreadableFileCountsAsSkipped;
var
  Hold: TFileStream;
begin
  L.SetPlace(L.OpenBook(FA, T1), 5, 1000, '');
  L.Save;
  L.SetPlace(Titled(L, 'a'), 9, 1000, '');
  Hold := TFileStream.Create(FLibFile, fmOpenReadWrite or fmShareExclusive);
  try
    if not LockIsEnforced(FLibFile) then
      Exit;   // nothing to test where the platform does not enforce the hold
    L.Save;
    AssertTrue('the change is kept', L.Dirty);
    AssertEquals('skipped', 1, L.SkippedSaves);
  finally
    Hold.Free;
  end;
  L.Save;
  AssertFalse('written', L.Dirty);
  AssertEquals(0, L.SkippedSaves);
end;

{ Triage T2: a bookmark added before a skipped save is still this run's change after it, so
  neither a read nor another copy's save in between takes it for one removed elsewhere. }
procedure TLibraryTest.SkippedSaveKeepsBookmarkMarks;
var
  A: TBookRecord;
  Lock: TFileLock;
  Id: string;
begin
  A := L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  Id := L.AddBookmark(A, 100, 1000, 'here', T1);
  AssertTrue('the other copy has the lock', TFileLock.Acquire(FLibFile, 100, Lock));
  try
    L.Save;
    AssertEquals('skipped', 1, L.SkippedSaves);
  finally
    Lock.Free;
  end;
  L2.SetPlace(Titled(L2, 'a'), 7, 1000, '');   // the other copy writes meanwhile
  L2.Save;
  L.Reload;
  AssertEquals('kept across a read', Id, MarkIds(L, 'a'));
  L.Save;
  AssertFalse('saved', L.Dirty);
  FreeAndNil(L2);
  L2 := Reload;
  AssertEquals('written', Id, MarkIds(L2, 'a'));
  AssertEquals('with the other copy''s place', 7, PositionIn(L2, 'a'));
end;

{ Triage T2, for a save that raises: the bookmark stays this run's change and goes out with
  the next save. }
procedure TLibraryTest.FailedWriteKeepsBookmarkMarks;
var
  A: TBookRecord;
  Id: string;
  Raised: Boolean;
begin
  A := L.OpenBook(FA, T1);
  L.Save;
  L2 := Reload;
  Id := L.AddBookmark(A, 100, 1000, 'here', T1);
  ForceDirectories(FLibFile + '.bak');
  WriteFile(FLibFile + '.bak' + PathDelim + 'x.txt', 'x');
  Raised := False;
  try
    L.Save;
  except
    on Exception do
      Raised := True;
  end;
  AssertTrue('save raised', Raised);
  AssertTrue(DeleteFile(FLibFile + '.bak' + PathDelim + 'x.txt'));
  AssertTrue(RemoveDir(FLibFile + '.bak'));
  L2.SetPlace(Titled(L2, 'a'), 7, 1000, '');   // the other copy writes meanwhile
  L2.Save;
  L.Reload;
  AssertEquals('kept across a read', Id, MarkIds(L, 'a'));
  L.Save;
  AssertFalse('saved', L.Dirty);
  FreeAndNil(L2);
  L2 := Reload;
  AssertEquals('written', Id, MarkIds(L2, 'a'));
  AssertEquals('with the other copy''s place', 7, PositionIn(L2, 'a'));
end;

{ A data folder where nothing can be created (here a file stands where its folder should
  be): nobody holds the lock, so the save fails at once with the reason, as a write that
  fails does, instead of waiting for it and counting a skip. }
procedure TLibraryTest.UncreatableLockFailsTheSaveAtOnce;
var
  Lib: TLibrary;
  Raised: Boolean;
  Start, Took: QWord;
begin
  WriteFile(FDir + 'afile', 'x');
  Lib := TLibrary.Create(FDir + 'afile' + PathDelim + 'library.json');
  try
    Lib.OpenBook(FA, T1);
    AssertTrue('a change to save', Lib.Dirty);
    Raised := False;
    Start := GetTickCount64;
    try
      Lib.Save;
    except
      on Exception do
        Raised := True;
    end;
    Took := GetTickCount64 - Start;
    AssertTrue('raised', Raised);
    AssertTrue('at once (' + IntToStr(Took) + ' ms)', Took < 500);
    AssertTrue('the change is kept', Lib.Dirty);
    AssertEquals('not a skipped save', 0, Lib.SkippedSaves);
  finally
    Lib.Free;
  end;
end;

{ A lock file that exists but cannot be written: no holder letting go would change that,
  so the save fails at once too. }
procedure TLibraryTest.ReadOnlyLockFileFailsTheSaveAtOnce;
var
  LockName: string;
  Raised: Boolean;
  Start, Took: QWord;
begin
  LockName := FLibFile + '.lock';
  WriteFile(LockName, '');
  L.OpenBook(FA, T1);
  if FileSetAttr(LockName, faReadOnly) <> 0 then
    Exit;   // this platform sets no such attribute: nothing to test
  try
    if not FileIsReadOnly(LockName) then
      Exit;   // writable all the same: nothing to test
    Raised := False;
    Start := GetTickCount64;
    try
      L.Save;
    except
      on Exception do
        Raised := True;
    end;
    Took := GetTickCount64 - Start;
    AssertTrue('raised', Raised);
    AssertTrue('at once (' + IntToStr(Took) + ' ms)', Took < 500);
    AssertTrue('the change is kept', L.Dirty);
    AssertEquals('not a skipped save', 0, L.SkippedSaves);
  finally
    FileSetAttr(LockName, faArchive);   // or the clean-up cannot delete it
  end;
end;

initialization
  RegisterTest(TLibraryTest);
end.
