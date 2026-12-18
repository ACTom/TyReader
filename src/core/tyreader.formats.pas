unit tyreader.formats;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  tyreader.encoding;

type
  TBookContent = record
    Text: UnicodeString;       // decoded, not normalized
    Encoding: TBookEncoding;   // the one actually used
  end;

  TBookImporter = function(const AFileName: string; AEncoding: TBookEncoding;
    out AContent: TBookContent; out AError: string): Boolean;

{ AExt is lower case, with the dot. }
procedure RegisterImporter(const AExt: string; AImporter: TBookImporter);
{ Picks the importer by extension, falling back to the TXT importer.
  Failure returns False with a Chinese message in AError; nothing is raised. }
function LoadBook(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent; out AError: string): Boolean;
function BookFileFilter: string;

implementation

uses
  Classes, SysUtils;

var
  GExts: TStringList;
  GImporters: array of TBookImporter;

function Msg(const AText: UTF8String): string;
begin
  Result := AText;
end;

procedure RegisterImporter(const AExt: string; AImporter: TBookImporter);
var
  I: Integer;
begin
  I := GExts.IndexOf(AExt);
  if I < 0 then
  begin
    I := GExts.Add(AExt);
    SetLength(GImporters, GExts.Count);
  end;
  GImporters[I] := AImporter;
end;

function ImportTxt(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent; out AError: string): Boolean;
var
  S: TFileStream;
  Bytes: RawByteString;
begin
  Result := False;
  AContent.Text := '';
  AContent.Encoding := AEncoding;
  AError := '';
  try
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Bytes, S.Size);
      if Length(Bytes) > 0 then S.ReadBuffer(Bytes[1], Length(Bytes));
    finally
      S.Free;
    end;
    SetCodePage(Bytes, CP_NONE, False);
    AContent.Text := DecodeBytes(Bytes, AEncoding, AContent.Encoding);
  except
    on E: Exception do
    begin
      AError := Msg('无法读取文件：') + AFileName;
      Exit;
    end;
  end;
  Result := True;
end;

function LoadBook(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent; out AError: string): Boolean;
var
  I: Integer;
  Importer: TBookImporter;
begin
  AContent.Text := '';
  AContent.Encoding := AEncoding;
  if not FileExists(AFileName) then
  begin
    AError := Msg('文件不存在：') + AFileName;
    Exit(False);
  end;
  Importer := @ImportTxt;
  I := GExts.IndexOf(LowerCase(ExtractFileExt(AFileName)));
  if I >= 0 then Importer := GImporters[I];
  try
    Result := Importer(AFileName, AEncoding, AContent, AError);
  except
    on Exception do
    begin
      // out of memory on a huge file, or an importer's own failure: never raised
      AContent.Text := '';
      AError := Msg('无法读取文件：') + AFileName;
      Result := False;
    end;
  end;
end;

function BookFileFilter: string;
begin
  Result := '文本文件 (*.txt)|*.txt|所有文件 (*.*)|*.*';
end;

initialization
  GExts := TStringList.Create;
  RegisterImporter('.txt', @ImportTxt);

finalization
  GExts.Free;
end.
