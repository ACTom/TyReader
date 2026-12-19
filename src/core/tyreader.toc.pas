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

{ APattern '' = automatic: the presets in order, the first that matches at least two paragraphs
  wins; when none does, the one with the most matches, a tie going to the earlier.
  False (and AError = the regex engine's message, AToc empty) when
  APattern does not compile or the engine fails while matching. ATruncated: more than
  MaxTocEntries paragraphs matched; the first MaxTocEntries are returned. }
function BuildToc(ADoc: TTextDoc; const APattern: UnicodeString; out AToc: TTocEntries;
  out ATruncated: Boolean; out AError: string): Boolean;

{ The last entry with Position <= APos; -1 before the first entry or when AToc is empty. }
function TocIndexAt(const AToc: TTocEntries; APos: Integer): Integer;

implementation

const
  // simplified and traditional forms: a book may be written in either, or converted
  Numerals = '0-9０-９零〇一二三四五六七八九十百千万萬两兩';
  SentenceMarks = '。！？，,!?';
  NoSentence = '[^' + SentenceMarks + ']*';
  Digit = '[0-9０-９]';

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

{ chinese: 第N章 (回 节 卷 集 部 篇), after an optional 正文, 卷N or 第N卷 (and the like), with no
  sentence after it; 第N回合… and 第N节课… are no headings. Also 卷N and the special headings.
  The characters that differ in traditional are there in both forms (节節 课課 万萬 两兩
  后记後記 尾声尾聲 终章終章), so the TOC of a converted text finds the same chapters.
  english: Chapter or Chap. and an Arabic or Roman number; a Roman number is all upper or all
  lower case, so "Chapter Mix" is no heading.
  number: 1-4 digits, alone or with a separator and a title, but not 1900-2099 (years) and not
  3.14 or 12:30 (a digit right after the separator).
  TRegExpr has no look-ahead: "not followed by X" is written as "nothing more, or a first
  character that is neither X nor a sentence mark". }
function TocPresetPattern(AIndex: Integer): UnicodeString;
begin
  case AIndex of
    0: Result := '^(((正文卷?|卷[' + Numerals + ']+|第[' + Numerals + ']+[卷集部篇])[ \t　]*)?'
         + '第[' + Numerals + ']+'
         + '([章卷集部篇]' + NoSentence
         + '|回([^合' + SentenceMarks + ']' + NoSentence + ')?'
         + '|[节節]([^课課' + SentenceMarks + ']' + NoSentence + ')?)'
         + '|卷[' + Numerals + ']+' + NoSentence
         + '|(序章|序言|楔子|引子|前言|尾声|尾聲|后记|后記|後記|终章|終章|番外)'
         + NoSentence + ')$';
    1: Result := '^[Cc][Hh][Aa][Pp]([Tt][Ee][Rr]|\.)\s*([0-9]+|[IVXLCDM]+|[ivxlcdm]+)\b';
    2: Result := '^(' + Digit + '{1,3}|[03-9０３-９]' + Digit + '{3}|[1１][0-8０-８]' + Digit
         + '{2}|[2２][1-9１-９]' + Digit + '{2})'
         + '([.．、:：　 ]([^0-9０-９' + SentenceMarks + ']' + NoSentence + ')?)?$';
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
