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
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FingerprintFollowsContent;
    procedure FingerprintFormat;
    procedure OpenCreatesThenFinds;
    procedure MovedFileKeepsItsRecord;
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
    end;
  finally
    Lock.Free;
  end;
end;

initialization
  RegisterTest(TLibraryTest);
end.
