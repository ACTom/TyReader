unit test.textdoc;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyreader.textdoc;

type
  TTextDocTest = class(TTestCase)
  published
    procedure Normalizes;
    procedure IndexesParagraphs;
    procedure EmptyDocument;
    procedure WhitespaceOnlyParagraphIsBlank;
    procedure TrailingNewlineMakesAnEmptyLastParagraph;
  end;

implementation

procedure TTextDocTest.Normalizes;
begin
  AssertTrue(NormalizeText('a'#13#10'b'#13'c'#10'd') = UnicodeString('a'#10'b'#10'c'#10'd'));
  AssertTrue(NormalizeText('a'#9'b'#0'c') = UnicodeString('a b c'));
  AssertTrue(NormalizeText(UnicodeString('a') + WideChar($2028) + 'b' + WideChar($2029) + 'c')
    = UnicodeString('a'#10'b'#10'c'));
end;

procedure TTextDocTest.IndexesParagraphs;
var
  D: TTextDoc;
  I: Integer;
begin
  D := TTextDoc.Create('ab'#10#10'cd');
  try
    AssertEquals(3, D.ParaCount);
    AssertEquals(0, D.ParaStart(0));  AssertEquals(2, D.ParaEnd(0));
    AssertEquals(3, D.ParaStart(1));  AssertEquals(3, D.ParaEnd(1));
    AssertEquals(4, D.ParaStart(2));  AssertEquals(6, D.ParaEnd(2));
    AssertEquals(0, D.ParaAt(0));     AssertEquals(0, D.ParaAt(2));
    AssertEquals(1, D.ParaAt(3));     AssertEquals(2, D.ParaAt(5));
    AssertEquals(2, D.ParaAt(999));   AssertEquals(0, D.ParaAt(-5));
    AssertTrue(D.IsBlankPara(1));     AssertFalse(D.IsBlankPara(0));
    for I := 0 to D.ParaCount - 1 do
      AssertEquals(I, D.ParaAt(D.ParaEnd(I)));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.EmptyDocument;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('');
  try
    AssertEquals(0, D.Length);
    AssertEquals(1, D.ParaCount);
    AssertEquals(0, D.ParaStart(0));  AssertEquals(0, D.ParaEnd(0));
    AssertTrue(D.IsBlankPara(0));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.WhitespaceOnlyParagraphIsBlank;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create(UnicodeString(WideChar($3000)) + WideChar($3000) + ' ');
  try
    AssertTrue(D.IsBlankPara(0));
  finally
    D.Free;
  end;
end;

procedure TTextDocTest.TrailingNewlineMakesAnEmptyLastParagraph;
var
  D: TTextDoc;
begin
  D := TTextDoc.Create('ab'#10);
  try
    AssertEquals(2, D.ParaCount);
    AssertEquals(3, D.ParaStart(1));
  finally
    D.Free;
  end;
end;

initialization
  RegisterTest(TTextDocTest);
end.
