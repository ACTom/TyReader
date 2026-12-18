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
    procedure EmptyFileLoads;
    procedure FileFilterListsTxt;
    procedure ImporterThatRaisesFailsQuietly;
  end;

implementation

const
  cHans: UTF8String = '这是一段简体中文的测试，没有签名。我们的时间不多了。';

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
var C: TBookContent; Err: string;
begin
  AssertTrue(LoadBook(FFile, beAuto, C, Err));
  AssertTrue(C.Text = UTF8Decode(cHans));
  AssertTrue(C.Encoding = beGBK);
end;

procedure TFormatsTest.UnknownExtensionUsesTxt;
var C: TBookContent; Err: string;
begin
  AssertTrue(LoadBook(FLogFile, beAuto, C, Err));
  AssertTrue(C.Text = UTF8Decode(cHans));
end;

procedure TFormatsTest.MissingFileFailsQuietly;
var C: TBookContent; Err: string;
begin
  AssertFalse(LoadBook(FDir + 'nope.txt', beAuto, C, Err));
  AssertTrue(Err <> '');
end;

procedure TFormatsTest.EmptyFileLoads;
var C: TBookContent; Err: string;
begin
  AssertTrue(LoadBook(FEmptyFile, beAuto, C, Err));
  AssertTrue(C.Text = '');
end;

function RaisingImporter(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent; out AError: string): Boolean;
begin
  Result := False;
  raise EOutOfMemory.Create('out of memory');
end;

procedure TFormatsTest.ImporterThatRaisesFailsQuietly;
var
  C: TBookContent;
  Err, Boom: string;
begin
  Boom := FDir + 'x.boom';
  WriteBytes(Boom, 'x');
  try
    RegisterImporter('.boom', @RaisingImporter);
    AssertFalse(LoadBook(Boom, beAuto, C, Err));
    AssertTrue('a message', Err <> '');
    AssertTrue('no text', C.Text = '');
  finally
    DeleteFile(Boom);
  end;
end;

procedure TFormatsTest.FileFilterListsTxt;
begin
  AssertEquals('文本文件 (*.txt)|*.txt|所有文件 (*.*)|*.*', BookFileFilter);
end;

initialization
  RegisterTest(TFormatsTest);
end.
