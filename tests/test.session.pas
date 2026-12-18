unit test.session;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LConvEncoding,
  tyreader.encoding, tyreader.bookshelf, tyreader.session;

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
    procedure ChangeEncodingReloadsAndRemembers;
    procedure ChangeEncodingNeedsAnOpenBook;
    procedure CloseRaisesWhenSavingFailsAndKeepsDirty;
    procedure DestroySwallowsSaveFailure;
    procedure UnreadableBookLeavesNoRecord;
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

initialization
  RegisterTest(TSessionTest);
end.
