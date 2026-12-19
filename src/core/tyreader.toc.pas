unit tyreader.toc;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  SysUtils, uregexpr, tyreader.textdoc;

type
  TTocEntry = record
    Title: UnicodeString;   // the paragraph, blanks (space, tab, U+3000, U+00A0) trimmed at both ends
    Position: Integer;      // the paragraph's start
  end;
  TTocEntries = array of TTocEntry;

const
  MaxTitleChars = 40;       // a paragraph longer than this (after trimming) is never a title
  MaxTocEntries = 5000;

function TocPresetCount: Integer;
function TocPresetKey(AIndex: Integer): string;
function TocPresetPattern(AIndex: Integer): UnicodeString;

{ APattern '' = automatic. False (and AError = the regex engine's message, AToc empty) when
  APattern does not compile or the engine fails while matching. ATruncated: more than
  MaxTocEntries paragraphs matched; the first MaxTocEntries are returned. }
function BuildToc(ADoc: TTextDoc; const APattern: UnicodeString; out AToc: TTocEntries;
  out ATruncated: Boolean; out AError: string): Boolean;

{ The last entry with Position <= APos; -1 before the first entry or when AToc is empty. }
function TocIndexAt(const AToc: TTocEntries; APos: Integer): Integer;

implementation

const
  Numerals = '0-9０-９零〇一二三四五六七八九十百千万两';
  NoSentence = '[^。！？，,!?]*';

function TocPresetCount: Integer;
begin
  Result := 3;
end;

function TocPresetKey(AIndex: Integer): string;
begin
  case AIndex of
    0: Result := 'chinese';
    1: Result := 'english';
    2: Result := 'number';
  else
    Result := '';
  end;
end;

function TocPresetPattern(AIndex: Integer): UnicodeString;
begin
  case AIndex of
    0: Result := '^(第[' + Numerals + ']+[章回节卷集部篇]' + NoSentence
         + '|卷[' + Numerals + ']+' + NoSentence
         + '|(序章|序言|楔子|引子|前言|尾声|后记|终章|番外)' + NoSentence + ')$';
    1: Result := '(?i)^chap(ter|\.)\s*([0-9]+|[ivxlcdm]+)\b';
    2: Result := '^[0-9０-９]{1,4}([.．、:：　 ]' + NoSentence + ')?$';
  else
    Result := '';
  end;
end;

function IsBlankUnit(C: WideChar): Boolean;
begin
  Result := (C = ' ') or (C = #9) or (C = WideChar($3000)) or (C = WideChar($00A0));
end;

type
  TMatcher = record
    Re: TRegExpr;
    Entries: TTocEntries;
    Count: Integer;   // all matches, also those past MaxTocEntries
  end;

procedure AddMatch(var M: TMatcher; const ATitle: UnicodeString; APos: Integer);
begin
  if M.Count < MaxTocEntries then
  begin
    if M.Count = System.Length(M.Entries) then
    begin
      if M.Count = 0 then
        SetLength(M.Entries, 64)
      else
        SetLength(M.Entries, M.Count * 2);
    end;
    M.Entries[M.Count].Title := ATitle;
    M.Entries[M.Count].Position := APos;
  end;
  Inc(M.Count);
end;

function RegexMessage(E: ERegExpr): string;
begin
  Result := E.Message;
  if Result = '' then
    Result := 'invalid pattern';
end;

function BuildToc(ADoc: TTextDoc; const APattern: UnicodeString; out AToc: TTocEntries;
  out ATruncated: Boolean; out AError: string): Boolean;
var
  Ms: array of TMatcher;
  I, J, S, E, K: Integer;
  Title: UnicodeString;
  Best: Integer;
  Automatic: Boolean;
begin
  AToc := nil;
  ATruncated := False;
  AError := '';
  Result := False;
  Automatic := APattern = '';
  if Automatic then
    SetLength(Ms, TocPresetCount)
  else
    SetLength(Ms, 1);
  for I := 0 to High(Ms) do
  begin
    Ms[I].Re := nil;
    Ms[I].Count := 0;
  end;
  try
    try
      for I := 0 to High(Ms) do
      begin
        Ms[I].Re := TRegExpr.Create;
        if Automatic then
          Ms[I].Re.Expression := TocPresetPattern(I)
        else
          Ms[I].Re.Expression := APattern;
        Ms[I].Re.Compile;
      end;
    except
      on Ex: ERegExpr do
      begin
        AError := RegexMessage(Ex);
        Exit;
      end;
    end;
    try
      for K := 0 to ADoc.ParaCount - 1 do
      begin
        S := ADoc.ParaStart(K);
        E := ADoc.ParaEnd(K);
        while (S < E) and IsBlankUnit(ADoc.Text[S + 1]) do
          Inc(S);
        while (E > S) and IsBlankUnit(ADoc.Text[E]) do
          Dec(E);
        if (E = S) or (E - S > MaxTitleChars) then
          Continue;
        Title := Copy(ADoc.Text, S + 1, E - S);
        for I := 0 to High(Ms) do
          if Ms[I].Re.Exec(Title) then
            AddMatch(Ms[I], Title, ADoc.ParaStart(K));
      end;
    except
      on Ex: ERegExpr do
      begin
        // the engine failed while matching: no TOC rather than part of one
        AError := RegexMessage(Ex);
        Exit;
      end;
    end;
    Best := 0;
    if Automatic then
    begin
      J := -1;
      for I := 0 to High(Ms) do
        if Ms[I].Count >= 2 then
        begin
          J := I;
          Break;
        end;
      if J >= 0 then
        Best := J
      else
        for I := 1 to High(Ms) do
          if Ms[I].Count > Ms[Best].Count then
            Best := I;
    end;
    ATruncated := Ms[Best].Count > MaxTocEntries;
    if ATruncated then
      Ms[Best].Count := MaxTocEntries;
    SetLength(Ms[Best].Entries, Ms[Best].Count);
    AToc := Ms[Best].Entries;
    Result := True;
  finally
    for I := 0 to High(Ms) do
      Ms[I].Re.Free;
  end;
end;

function TocIndexAt(const AToc: TTocEntries; APos: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Result := -1;
  Lo := 0;
  Hi := System.Length(AToc) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if AToc[Mid].Position <= APos then
    begin
      Result := Mid;
      Lo := Mid + 1;
    end
    else
      Hi := Mid - 1;
  end;
end;

end.
