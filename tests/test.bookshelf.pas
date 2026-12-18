unit test.bookshelf;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.jsonfile, tyreader.bookshelf;

type
  TLibraryTest = class(TTestCase)
  private
    FDir, FLibFile, FA, FB, FC, FCopyOfA, FMoved: string;
    T1, T2, T3: TDateTime;
    L, L2: TLibrary;
    procedure WriteFile(const AFileName, AContent: string);
    procedure RemoveAll;
    function Reload: TLibrary;
    function PositionIn(ALib: TLibrary; const ATitle: string): Integer;
    function Titled(ALib: TLibrary; const ATitle: string): TBookRecord;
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
  end;

implementation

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
  L.SetPosition(B, 123, 1000);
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
  L.SetPosition(B, 10, 17);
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
  L.SetPosition(B, 77, 500);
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
      L.SetPosition(B, 5, 10);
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
  A := L.OpenBook(FA, T1);  L.SetPosition(A, 5000, 20000);  L.Save;
  B := L2.OpenBook(FB, T2); L2.SetPosition(B, 700, 20000);  L2.Save;
  L.SetPosition(A, 9000, 20000);  L.Save;
  L2.SetPosition(B, 1200, 20000); L2.Save;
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
  L.SetPosition(L.OpenBook(FA, T1), 100, 20000);
  L.Save;
  L2 := Reload;
  A := L.Recent(1)[0];
  L.SetPosition(A, 9000, 20000);  L.Save;
  L2.SetPosition(L2.OpenBook(FB, T2), 700, 20000);  L2.Save;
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
  L2.SetPosition(L2.OpenBook(FC, T2), 3, 30);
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

{ S1: copy 1 read a, moved on to b; copy 2 then read a further. Copy 1's next save must
  not put a back, and copy 1 reopening a starts where copy 2 left it. }
procedure TLibraryTest.OtherCopysLaterPositionWins;
var
  B: TBookRecord;
  L3: TLibrary;
begin
  L.SetPosition(L.OpenBook(FA, T1), 5000, 20000);
  B := L.OpenBook(FB, T2);
  L.Save;
  L2 := Reload;
  AssertEquals('copy 2 sees copy 1''s place', 5000, L2.OpenBook(FA, T3).Position);
  L2.SetPosition(Titled(L2, 'a'), 9000, 20000);
  L2.Save;
  L.SetPosition(B, 700, 20000);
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
  L.SetPosition(L.OpenBook(FA, T1), 300, 20000);
  L.Save;
  L2 := Reload;
  L2.Remove(Titled(L2, 'a'));
  L2.Save;
  L.SetPosition(L.OpenBook(FB, T2), 5, 20000);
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
  L.SetPosition(A, 5000, 20000);
  L.Save;
  L2 := Reload;
  L2.SetPosition(Titled(L2, 'a'), 9000, 20000);
  L2.Save;
  L.SetPosition(A, 5000, 20000);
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
  L2.SetPosition(L2.OpenBook(FB, T2), 5, 20000);
  L2.Save;
  L.SetPosition(L.OpenBook(FC, T3), 1, 30);   // a read of the file while a is open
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

initialization
  RegisterTest(TLibraryTest);
end.
