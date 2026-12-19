unit test.search;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.search, test.support;

type
  TSearchTest = class(TTestCase)
  private
    function Find(const AText, AQuery: UnicodeString; ARegex: Boolean;
      out AHits: TSearchHits): Boolean;
  published
    procedure PlainIgnoresAsciiCase;
    procedure PlainHitsDoNotOverlap;
    procedure ChineseText;
    procedure RegexFindsPatterns;
    procedure RegexIsCaseSensitiveUnlessToldNot;
    procedure RegexLinesAreParagraphs;
    procedure EmptyMatchesAreSkipped;
    procedure InvalidRegexReportsError;
    procedure MatchTimeRegexFailureReportsError;
    procedure EmptyQueryFindsNothing;
    procedure HitsAreCapped;
    procedure NextAndPrevWrap;
    procedure ParseJumpTargets;
    procedure LargeBookSearchIsQuick;
  end;

implementation

function TSearchTest.Find(const AText, AQuery: UnicodeString; ARegex: Boolean;
  out AHits: TSearchHits): Boolean;
var
  Trunc: Boolean;
  Err: string;
begin
  Result := FindAll(AText, AQuery, ARegex, AHits, Trunc, Err);
end;

procedure TSearchTest.PlainIgnoresAsciiCase;
var
  H: TSearchHits;
begin
  AssertTrue(Find('Hello hello HELLO', 'hello', False, H));
  AssertEquals(3, Length(H));
  AssertEquals(0, H[0].Position);
  AssertEquals(6, H[1].Position);
  AssertEquals(12, H[2].Position);
  AssertEquals(5, H[0].Length);
end;

procedure TSearchTest.PlainHitsDoNotOverlap;
var
  H: TSearchHits;
begin
  AssertTrue(Find('aaaa', 'aa', False, H));
  AssertEquals(2, Length(H));
  AssertEquals(0, H[0].Position);
  AssertEquals(2, H[1].Position);
end;

procedure TSearchTest.ChineseText;
var
  H: TSearchHits;
begin
  AssertTrue(Find('信上写着信上', '信上', False, H));
  AssertEquals(2, Length(H));
  AssertEquals(0, H[0].Position);
  AssertEquals(4, H[1].Position);
end;

procedure TSearchTest.RegexFindsPatterns;
var
  H: TSearchHits;
begin
  AssertTrue(Find('雨还在下，雨下', '雨.{0,2}下', True, H));
  AssertEquals(2, Length(H));
  AssertEquals(0, H[0].Position);
  AssertEquals(4, H[0].Length);
  AssertEquals(5, H[1].Position);
  AssertEquals(2, H[1].Length);
end;

procedure TSearchTest.RegexIsCaseSensitiveUnlessToldNot;
var
  H: TSearchHits;
begin
  AssertTrue(Find('Abc abc', 'abc', True, H));
  AssertEquals(1, Length(H));
  AssertEquals(4, H[0].Position);
  AssertTrue(Find('Abc abc', '(?i)abc', True, H));
  AssertEquals(2, Length(H));
end;

procedure TSearchTest.RegexLinesAreParagraphs;
var
  H: TSearchHits;
  T: UnicodeString;
begin
  T := 'ab' + #10 + 'cd';
  AssertTrue(Find(T, '^c', True, H));
  AssertEquals(1, Length(H));
  AssertEquals(3, H[0].Position);
  AssertTrue(Find(T, 'b.c', True, H));
  AssertEquals(0, Length(H));
  AssertTrue(Find(T, 'b\nc', True, H));
  AssertEquals(1, Length(H));
end;

procedure TSearchTest.EmptyMatchesAreSkipped;
var
  H: TSearchHits;
begin
  AssertTrue(Find('abxxc', 'x*', True, H));
  AssertEquals(1, Length(H));
  AssertEquals(2, H[0].Position);
  AssertEquals(2, H[0].Length);
  AssertTrue(Find('abxxc', '^', True, H));
  AssertEquals(0, Length(H));
end;

procedure TSearchTest.InvalidRegexReportsError;
var
  H: TSearchHits;
  Trunc: Boolean;
  Err: string;
begin
  AssertFalse(FindAll('abc', '(', True, H, Trunc, Err));
  AssertTrue(Err <> '');
end;

{ A pattern that compiles but makes the engine raise while matching: no hits, no exception. }
procedure TSearchTest.MatchTimeRegexFailureReportsError;
var
  H: TSearchHits;
  Trunc: Boolean;
  Err: string;
begin
  // the engine skips 'x' and 'y' (no match can start there) and runs the pattern at the 'a'
  AssertFalse(FindAll('xy' + #10 + 'xay', LoopStackPattern, True, H, Trunc, Err));
  AssertTrue('failed while matching: ' + Err, Pos('loop stack', Err) > 0);
  AssertEquals(0, Length(H));
  AssertFalse(Trunc);
end;

procedure TSearchTest.EmptyQueryFindsNothing;
var
  H: TSearchHits;
  Trunc: Boolean;
  Err: string;
begin
  AssertFalse(FindAll('abc', '', False, H, Trunc, Err));
  AssertFalse(FindAll('abc', '', True, H, Trunc, Err));
end;

procedure TSearchTest.HitsAreCapped;
var
  H: TSearchHits;
  Trunc: Boolean;
  Err: string;
  S: UnicodeString;
begin
  SetLength(S, 200000);
  FillWord(S[1], 200000, Ord(WideChar('a')));
  AssertTrue(FindAll(S, 'a', False, H, Trunc, Err));
  AssertEquals(MaxSearchHits, Length(H));
  AssertTrue(Trunc);
  AssertTrue(FindAll(S, 'a', True, H, Trunc, Err));
  AssertEquals(MaxSearchHits, Length(H));
  AssertTrue(Trunc);
  AssertTrue(FindAll('aaa', 'a', False, H, Trunc, Err));
  AssertFalse(Trunc);
end;

procedure TSearchTest.NextAndPrevWrap;
var
  H: TSearchHits;
begin
  H := nil;
  AssertEquals(-1, NextHit(H, 0));
  AssertEquals(-1, PrevHit(H, 0));
  SetLength(H, 3);
  H[0].Position := 10; H[0].Length := 1;
  H[1].Position := 20; H[1].Length := 1;
  H[2].Position := 30; H[2].Length := 1;
  AssertEquals(0, NextHit(H, -1));
  AssertEquals(1, NextHit(H, 10));
  AssertEquals(0, NextHit(H, 30));
  AssertEquals(2, PrevHit(H, 10));
  AssertEquals(1, PrevHit(H, 25));
end;

procedure TSearchTest.ParseJumpTargets;
var
  P: Integer;
  procedure Ok(const S: string; AExpect: Integer);
  begin
    AssertTrue(S, ParseJumpTarget(S, 1000, P));
    AssertEquals(S, AExpect, P);
  end;
  procedure Bad(const S: string);
  begin
    AssertFalse(S, ParseJumpTarget(S, 1000, P));
  end;
begin
  Ok('50%', 500);
  Ok(' 12.5 ' + UTF8Encode(UnicodeString(#$FF05)) + ' ', 125);
  Ok('100%', 1000);
  Ok('0', 0);
  Ok('120000', 1000);
  Bad('101%'); Bad('-5'); Bad('abc'); Bad(''); Bad('5%%');
end;

procedure TSearchTest.LargeBookSearchIsQuick;
var
  S: UnicodeString;
  H: TSearchHits;
  Trunc: Boolean;
  Err: string;
  T: QWord;
  Para, Hit, Head: UnicodeString;
  I: Integer;
begin
  Para := UTF8Decode('他说今天的天气不错，信上写着很多事情，窗外一片安静。') + #10;
  Hit := UTF8Decode('雨声渐小下');
  S := '';
  while Length(S) < 5000000 do
    S := S + Para;
  // a sparse sprinkling of the regex target
  for I := 0 to 999 do
    Move(Hit[1], S[1 + I * 4999], Length(Hit) * SizeOf(WideChar));
  Head := UTF8Decode('第') + UnicodeString('123') + UTF8Decode('章');
  for I := 0 to 499 do
    Move(Head[1], S[1 + I * 9973 + 7], Length(Head) * SizeOf(WideChar));
  T := GetTickCount64;
  AssertTrue(FindAll(S, UTF8Decode('今天'), False, H, Trunc, Err));
  T := GetTickCount64 - T;
  AssertTrue('plain ' + IntToStr(T) + ' ms', T < 300);
  AssertTrue(Length(H) > 0);
  T := GetTickCount64;
  AssertTrue(FindAll(S, UTF8Decode('雨.{0,4}下'), True, H, Trunc, Err));
  T := GetTickCount64 - T;
  AssertTrue('regex ' + IntToStr(T) + ' ms', T < 1500);
  AssertTrue(Length(H) > 0);
  T := GetTickCount64;
  AssertTrue(FindAll(S, UTF8Decode('第\d+章'), True, H, Trunc, Err));
  T := GetTickCount64 - T;
  AssertTrue('regex with escape ' + IntToStr(T) + ' ms', T < 1500);
  AssertTrue(Length(H) > 0);
end;

initialization
  RegisterTest(TSearchTest);
end.
