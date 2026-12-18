unit test.cmdline;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry,
  tyreader.cmdline;

type
  TCmdLineTest = class(TTestCase)
  published
    procedure NoArguments;
    procedure OneBook;
    procedure DataDirAndBookKeepSpaces;
    procedure LastDataDirFirstBook;
    procedure EmptyDataDir;
    procedure RunnerArgumentsLookLikeABook;
  end;

implementation

procedure TCmdLineTest.NoArguments;
var
  Dir, Book: string;
begin
  ParseCommandLine([], Dir, Book);
  AssertEquals('', Dir);
  AssertEquals('', Book);
end;

procedure TCmdLineTest.OneBook;
var
  Dir, Book: string;
begin
  ParseCommandLine(['book.txt'], Dir, Book);
  AssertEquals('', Dir);
  AssertEquals('book.txt', Book);
end;

procedure TCmdLineTest.DataDirAndBookKeepSpaces;
var
  Dir, Book: string;
begin
  ParseCommandLine(['--data-dir=D:\x y', 'my book.txt'], Dir, Book);
  AssertEquals('D:\x y', Dir);
  AssertEquals('my book.txt', Book);
end;

procedure TCmdLineTest.LastDataDirFirstBook;
var
  Dir, Book: string;
begin
  ParseCommandLine(['-x', '--data-dir=a', '--data-dir=b', 'one.txt', 'two.txt'], Dir, Book);
  AssertEquals('b', Dir);
  AssertEquals('one.txt', Book);
end;

procedure TCmdLineTest.EmptyDataDir;
var
  Dir, Book: string;
begin
  ParseCommandLine(['--data-dir='], Dir, Book);
  AssertEquals('', Dir);
  AssertEquals('', Book);
end;

{ Why the form must not read the process command line: the test runner's own
  arguments would be taken for a book. }
procedure TCmdLineTest.RunnerArgumentsLookLikeABook;
var
  Dir, Book: string;
begin
  ParseCommandLine(['-s', 'TMainFormTest'], Dir, Book);
  AssertEquals('', Dir);
  AssertEquals('TMainFormTest', Book);
end;

initialization
  RegisterTest(TCmdLineTest);

end.
