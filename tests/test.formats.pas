unit test.formats;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, LConvEncoding,
  tyreader.encoding, tyreader.formats;

type
  TFormatsTest = class(TTestCase)
  private
    FDir, FFile, FLogFile, FEmptyFile: string;
    procedure WriteBytes(const AFileName: string; const ABytes: RawByteString);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure LoadsTxt;
    procedure UnknownExtensionUsesTxt;
    procedure MissingFileFailsQuietly;
    procedure LockedFileIsUnreadable;
    procedure EmptyFileLoads;
    procedure ImporterThatRaisesFailsQuietly;
    procedure ImporterFailureIsPassedOn;
    procedure ExtensionsAreMatchedInAnyCase;
    procedure ExtensionsStartWithTxt;
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';

var
  GAbcCalls: Integer;
  GAbcFile: string;

procedure TFormatsTest.WriteBytes(const AFileName: string; const ABytes: RawByteString);
var S: TFileStream;
begin
  S := TFileStream.Create(AFileName, fmCreate);
  try
    if Length(ABytes) > 0 then S.WriteBuffer(ABytes[1], Length(ABytes));
  finally
    S.Free;
  end;
end;

procedure TFormatsTest.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tyreader_formats_test' + PathDelim;
  ForceDirectories(FDir);
  FFile := FDir + 'x.txt';
  FLogFile := FDir + 'x.log';
  FEmptyFile := FDir + 'empty.txt';
  WriteBytes(FFile, UTF8ToCP936(cHans));
  WriteBytes(FLogFile, UTF8ToCP936(cHans));
  WriteBytes(FEmptyFile, '');
end;

procedure TFormatsTest.TearDown;
begin
  DeleteFile(FFile);
  DeleteFile(FLogFile);
  DeleteFile(FEmptyFile);
  RemoveDir(FDir);
end;

procedure TFormatsTest.LoadsTxt;
var C: TBookContent;
begin
  AssertTrue(LoadBook(FFile, beAuto, C) = leNone);
  AssertTrue(C.Text = UTF8Decode(cHans));
  AssertTrue(C.Encoding = beGBK);
  AssertTrue('a text file has no chapters of its own', C.Chapters = nil);
  AssertFalse('nor a fixed encoding', C.FixedEncoding);
end;

procedure TFormatsTest.UnknownExtensionUsesTxt;
var C: TBookContent;
begin
  AssertTrue(LoadBook(FLogFile, beAuto, C) = leNone);
  AssertTrue(C.Text = UTF8Decode(cHans));
end;

procedure TFormatsTest.MissingFileFailsQuietly;
var C: TBookContent;
begin
  AssertTrue(LoadBook(FDir + 'nope.txt', beAuto, C) = leMissing);
  AssertTrue('no text', C.Text = '');
end;

{ Ruling P1: a directory is no file at all (FileExists is False for it); a file another handle
  holds exclusively is one that cannot be read. }
procedure TFormatsTest.LockedFileIsUnreadable;
var
  C: TBookContent;
  Lock, Probe: TFileStream;
begin
  Lock := TFileStream.Create(FFile, fmOpenReadWrite or fmShareExclusive);
  try
    Probe := nil;
    try
      Probe := TFileStream.Create(FFile, fmOpenRead or fmShareDenyNone);
    except
      on EFOpenError do
        Probe := nil;
    end;
    if Probe <> nil then
    begin
      Probe.Free;
      Exit;   // this platform does not enforce the lock: nothing to check
    end;
    AssertTrue(LoadBook(FFile, beAuto, C) = leUnreadable);
    AssertTrue('no text', C.Text = '');
  finally
    Lock.Free;
  end;
end;

procedure TFormatsTest.EmptyFileLoads;
var C: TBookContent;
begin
  AssertTrue(LoadBook(FEmptyFile, beAuto, C) = leNone);
  AssertTrue(C.Text = '');
end;

function RaisingImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  Result := leNone;
  raise EOutOfMemory.Create('out of memory');
end;

procedure TFormatsTest.ImporterThatRaisesFailsQuietly;
var
  C: TBookContent;
  Boom: string;
begin
  Boom := FDir + 'x.boom';
  WriteBytes(Boom, 'x');
  RegisterImporter('.boom', @RaisingImporter);
  try
    AssertTrue(LoadBook(Boom, beAuto, C) = leUnreadable);
    AssertTrue('no text', C.Text = '');
  finally
    UnregisterImporter('.boom');
    DeleteFile(Boom);
  end;
end;

{ Fails after filling in some of the content: none of it reaches the caller. }
function BrokenImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  AContent.Text := 'half';
  AContent.Encoding := beUTF16LE;
  AContent.FixedEncoding := True;
  SetLength(AContent.Chapters, 1);
  AContent.Chapters[0].Title := 'one';
  AContent.Chapters[0].Position := 0;
  Result := leBadFormat;
end;

procedure TFormatsTest.ImporterFailureIsPassedOn;
var
  C: TBookContent;
  Bad: string;
begin
  Bad := FDir + 'x.bad';
  WriteBytes(Bad, 'x');
  RegisterImporter('.bad', @BrokenImporter);
  try
    AssertTrue(LoadBook(Bad, beGBK, C) = leBadFormat);
    AssertTrue('no text', C.Text = '');
    AssertTrue('no chapters', C.Chapters = nil);
    AssertFalse(C.FixedEncoding);
    AssertTrue('the encoding asked for', C.Encoding = beGBK);
  finally
    UnregisterImporter('.bad');
    DeleteFile(Bad);
  end;
end;

function AbcImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
begin
  Inc(GAbcCalls);
  GAbcFile := AFileName;
  AContent.Text := 'abc';
  AContent.Encoding := beUTF8;
  AContent.FixedEncoding := True;
  AContent.Chapters := nil;
  Result := leNone;
end;

{ Ledger L54: the extension is registered and looked up in any case. }
procedure TFormatsTest.ExtensionsAreMatchedInAnyCase;
var
  C: TBookContent;
  Lower, Upper: string;
  Exts: TStringArray;
  I, Found: Integer;
begin
  Lower := FDir + 'x.abc';
  Upper := FDir + 'X.ABC';
  WriteBytes(Lower, 'x');
  WriteBytes(Upper, 'x');   // the same file where names ignore case
  GAbcCalls := 0;
  RegisterImporter('.ABC', @AbcImporter);
  try
    AssertTrue(LoadBook(Lower, beAuto, C) = leNone);
    AssertEquals('the importer read it', 1, GAbcCalls);
    AssertEquals(Lower, GAbcFile);
    AssertTrue(C.Text = 'abc');
    AssertTrue(C.FixedEncoding);
    AssertTrue(LoadBook(Upper, beAuto, C) = leNone);
    AssertEquals('and the upper-case name', 2, GAbcCalls);
    AssertEquals(Upper, GAbcFile);
    Exts := BookExtensions;
    Found := 0;
    for I := 0 to High(Exts) do
    begin
      AssertTrue('lower case: ' + Exts[I], Exts[I] = LowerCase(Exts[I]));
      if Exts[I] = '.abc' then
        Inc(Found);
    end;
    AssertEquals('listed once, in lower case', 1, Found);
    RegisterImporter('.Abc', @AbcImporter);
    AssertEquals('registering again replaces it', Length(Exts), Length(BookExtensions));
    UnregisterImporter('.ABC');
    Exts := BookExtensions;
    for I := 0 to High(Exts) do
      AssertFalse('gone again', Exts[I] = '.abc');
    AssertTrue(LoadBook(Lower, beAuto, C) = leNone);
    AssertEquals('read as text again', 2, GAbcCalls);
    AssertTrue(C.Text = 'x');
  finally
    UnregisterImporter('.abc');
    DeleteFile(Lower);
    DeleteFile(Upper);
  end;
end;

procedure TFormatsTest.ExtensionsStartWithTxt;
var
  Exts: TStringArray;
begin
  Exts := BookExtensions;
  AssertTrue(Length(Exts) >= 1);
  AssertEquals('.txt', Exts[0]);
end;

initialization
  RegisterTest(TFormatsTest);
end.
