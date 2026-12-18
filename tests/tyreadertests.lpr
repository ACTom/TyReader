program tyreadertests;

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, consoletestrunner,
  tyControls.BuiltinThemes,
  test.smoke, test.encoding, test.formats, test.textdoc, test.layout, test.pager, test.settings,
  test.bookshelf, test.session, test.view, test.mainform;

type
  TTyTestRunner = class(consoletestrunner.TTestRunner)
  end;

var
  App: TTyTestRunner;

begin
  Application.Initialize;
  TyRegisterBuiltinThemes;
  App := TTyTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'TyReader tests';
  App.Run;
  App.Free;
end.
