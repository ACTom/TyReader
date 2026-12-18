unit test.session;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LConvEncoding,
  tyreader.encoding, tyreader.formats, tyreader.textdoc, tyreader.layout, tyreader.pager,
  tyreader.bookshelf, tyreader.session;

type
  TSessionTest = class(TTestCase)
  private
    FDir, FLibFile, FA, FB, FEmpty, F200, FGbk: string;
    T1, T2: TDateTime;
    Lib, L2: TLibrary;
    S: TReaderSession;
    Err: string;
    procedure WriteFile(const AFileName: string; const AContent: RawByteString);
    procedure RemoveAll;
    procedure BreakSaving;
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
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';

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
  AssertTrue(S.Open(FA, T1, Err));
  AssertTrue(S.Doc.Length > 0);
  AssertEquals(0, S.StartPos);
  S.NotePosition(10);
  S.Close;
  AssertFalse(S.IsOpen);
  AssertTrue(S.Open(FA, T2, Err));
  AssertEquals(10, S.StartPos);
end;

procedure TSessionTest.MissingFileFailsQuietly;
begin
  AssertFalse(S.Open(FDir + 'nope.txt', T1, Err));
  AssertTrue(Err <> '');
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
    AssertFalse(S.Open(FA, T1, Err));
    AssertTrue(Err <> '');
    AssertFalse(S.IsOpen);
  finally
    Lock.Free;
  end;
end;

procedure TSessionTest.EmptyFileOpens;
begin
  AssertTrue(S.Open(FEmpty, T1, Err));
  AssertEquals(0, S.Doc.Length);
end;

procedure TSessionTest.OpeningAnotherBookSavesTheFirst;
begin
  AssertTrue(S.Open(FA, T1, Err));
  S.NotePosition(5);
  AssertTrue(S.Open(FB, T2, Err));
  AssertEquals(5, Lib.Recent(2)[1].Position);
  L2 := TLibrary.Create(FLibFile);
  // the file holds what was saved when the first book was closed
  AssertEquals(1, L2.Count);
  AssertEquals(5, L2.Recent(1)[0].Position);
end;

procedure TSessionTest.FlushWritesTheLibrary;
begin
  AssertTrue(S.Open(FA, T1, Err));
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
  AssertTrue(S.Open(F200, T2, Err));
  AssertEquals(100, S.StartPos);
end;

{ New chapters appended to the file: the same book, its place scaled to the new length. }
procedure TSessionTest.EditedFileKeepsItsPlace;
var
  Stream: TFileStream;
  More: RawByteString;
begin
  AssertTrue(S.Open(F200, T1, Err));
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
  AssertTrue(S.Open(F200, T2, Err));
  AssertEquals('one record', 1, Lib.Count);
  AssertEquals('the place scaled from 100 of 200 to 400', 200, S.StartPos);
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
  AssertTrue(S.Open(F200, T1, Err));
  S.NotePosition(50);
  AssertTrue(S.Open(FB, T2, Err));
  L2 := TLibrary.Create(FLibFile);
  S2 := TReaderSession.Create(L2);
  try
    AssertTrue(S2.Open(F200, T2, Err));
    AssertEquals(50, S2.StartPos);
    S2.NotePosition(90);
    S2.Close;
  finally
    S2.Free;
  end;
  S.NotePosition(5);
  S.Flush;               // copy 1's periodic save while it reads the other book
  AssertTrue(S.Open(F200, T2 + 1, Err));
  AssertEquals('where the other copy left it', 90, S.StartPos);
end;

{ A book open in two copies, read in one: the other's periodic flush stores nothing. }
procedure TSessionTest.IdleCopyDoesNotOverwriteTheReadingOne;
var
  S2: TReaderSession;
  L3: TLibrary;
begin
  AssertTrue(S.Open(F200, T1, Err));
  S.NotePosition(50);
  S.Flush;
  L2 := TLibrary.Create(FLibFile);
  S2 := TReaderSession.Create(L2);
  try
    AssertTrue(S2.Open(F200, T2, Err));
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
  AssertTrue(S.Open(FGbk, T1, Err));
  AssertTrue(S.Doc.Text = UTF8Decode(cHans));
  AssertTrue(S.ChangeEncoding(beBig5, Err));
  AssertEquals('big5', S.Book.Encoding);
  AssertTrue(S.Doc.Text <> UTF8Decode(cHans));
  S.Close;
  AssertTrue(S.Open(FGbk, T2, Err));
  AssertTrue(S.Doc.Text <> UTF8Decode(cHans));
  AssertTrue(S.ChangeEncoding(beAuto, Err));
  AssertTrue(S.Doc.Text = UTF8Decode(cHans));
end;

procedure TSessionTest.ChangeEncodingNeedsAnOpenBook;
begin
  AssertFalse(S.ChangeEncoding(beGBK, Err));
end;

procedure TSessionTest.CloseRaisesWhenSavingFailsAndKeepsDirty;
var
  Raised: Boolean;
begin
  AssertTrue(S.Open(FA, T1, Err));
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
  AssertTrue(Other.Open(FA, T1, Err));
  Other.Flush;
  BreakSaving;
  Other.NotePosition(4);
  Other.Free;
  AssertTrue(Lib.Dirty);
end;

procedure TSessionTest.UnreadableBookLeavesNoRecord;
begin
  AssertFalse(S.Open(FDir + 'nope.txt', T1, Err));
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
  cNames: array[0..1] of string = ('gbk-10mb.txt', 'one-line.txt');
  cLimitMs = 1500;
  cRuns = 3;
var
  Dir, Path, Error: string;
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
      AssertTrue(Error, LoadBook(Path, beAuto, Content, Error));
      TLoad := GetTickCount64 - T0;
      T0 := GetTickCount64;
      Doc := TTextDoc.Create(Content.Text);
      TDoc := GetTickCount64 - T0;
      Pager := TReaderPager.Create(Doc);
      try
        T0 := GetTickCount64;
        Pager.Configure(Params, Metrics, @WidthOfCodePoint);
        Lines := Pager.VisibleLines;
        TPage := GetTickCount64 - T0;
      finally
        Pager.Free;
        Doc.Free;
      end;
      AssertTrue(Length(Lines) > 0);
      // the whole path through the session
      T0 := GetTickCount64;
      AssertTrue(Error, S.Open(Path, Now, Error));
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
      AssertTrue(cNames[N] + ' lays out a page', Length(Lines) > 0);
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

initialization
  RegisterTest(TSessionTest);
end.
