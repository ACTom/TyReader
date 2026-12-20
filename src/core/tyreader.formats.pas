unit tyreader.formats;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, tyreader.encoding, tyreader.toc;

type
  { Why a book could not be loaded; the interface chooses the words. }
  TLoadError = (leNone, leMissing, leUnreadable, leBadFormat);

  TBookContent = record
    Text: UnicodeString;      // decoded; already NormalizeText'ed when Chapters <> nil
    Encoding: TBookEncoding;  // the one used
    FixedEncoding: Boolean;   // the format fixes the encoding (UMD, EPUB): the encoding menu is off
    Chapters: TTocEntries;    // the book's own chapters, positions into Text; nil for TXT
  end;

  { Reads AFileName (which exists) into AContent. Returns leNone, or why it failed:
    leUnreadable when the file cannot be read, leBadFormat when it is not of the format or is
    damaged. Should not raise; LoadBook turns anything raised into leUnreadable. }
  TBookImporter = function(const AFileName: string; AEncoding: TBookEncoding;
    out AContent: TBookContent): TLoadError;

{ AExt with the dot, in any case; registering an extension again replaces its importer. }
procedure RegisterImporter(const AExt: string; AImporter: TBookImporter);
{ Forgets the importer of AExt (any case); nothing when there is none. }
procedure UnregisterImporter(const AExt: string);
{ Picks the importer by extension, falling back to the TXT importer. leMissing when no file
  is there. On failure AContent holds no text and no chapters. Never raises. }
function LoadBook(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
{ The registered extensions: lower case, with the dot, in registration order ('.txt' first). }
function BookExtensions: TStringArray;

implementation

uses
  Classes;

type
  TImporterEntry = record
    Ext: string;   // lower case, with the dot
    Importer: TBookImporter;
  end;

var
  GImporters: array of TImporterEntry;

procedure ClearContent(out AContent: TBookContent; AEncoding: TBookEncoding);
begin
  AContent.Text := '';
  AContent.Encoding := AEncoding;
  AContent.FixedEncoding := False;
  AContent.Chapters := nil;
end;

function IndexOfExt(const AExt: string): Integer;
var
  Ext: string;
  I: Integer;
begin
  Ext := LowerCase(AExt);
  for I := 0 to High(GImporters) do
    if GImporters[I].Ext = Ext then
      Exit(I);
  Result := -1;
end;

procedure RegisterImporter(const AExt: string; AImporter: TBookImporter);
var
  I: Integer;
begin
  I := IndexOfExt(AExt);
  if I < 0 then
  begin
    I := Length(GImporters);
    SetLength(GImporters, I + 1);
    GImporters[I].Ext := LowerCase(AExt);
  end;
  GImporters[I].Importer := AImporter;
end;

procedure UnregisterImporter(const AExt: string);
var
  I, J: Integer;
begin
  I := IndexOfExt(AExt);
  if I < 0 then
    Exit;
  for J := I to High(GImporters) - 1 do
    GImporters[J] := GImporters[J + 1];
  SetLength(GImporters, Length(GImporters) - 1);
end;

function BookExtensions: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(GImporters));
  for I := 0 to High(GImporters) do
    Result[I] := GImporters[I].Ext;
end;

function ImportTxt(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
var
  S: TFileStream;
  Bytes: RawByteString;
begin
  ClearContent(AContent, AEncoding);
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
    on Exception do
      Exit(leUnreadable);
  end;
  Result := leNone;
end;

function LoadBook(const AFileName: string; AEncoding: TBookEncoding;
  out AContent: TBookContent): TLoadError;
var
  I: Integer;
  Importer: TBookImporter;
begin
  ClearContent(AContent, AEncoding);
  if not FileExists(AFileName) then
    Exit(leMissing);
  Importer := @ImportTxt;
  I := IndexOfExt(ExtractFileExt(AFileName));
  if I >= 0 then Importer := GImporters[I].Importer;
  try
    Result := Importer(AFileName, AEncoding, AContent);
  except
    on Exception do
      // out of memory on a huge file, or an importer's own failure: never raised
      Result := leUnreadable;
  end;
  if Result <> leNone then
    ClearContent(AContent, AEncoding);
end;

initialization
  RegisterImporter('.txt', @ImportTxt);

end.
