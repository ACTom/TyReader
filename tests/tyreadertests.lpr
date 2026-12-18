program tyreadertests;

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, consoletestrunner,
  tyControls.BuiltinThemes, tyControls.Controller,
  test.smoke, test.encoding, test.formats, test.textdoc, test.layout, test.pager, test.settings,
  test.bookshelf, test.session, test.view, test.mainform, test.cmdline, test.settingsform;

type
  TTyTestRunner = class(consoletestrunner.TTestRunner)
  end;

var
  App: TTyTestRunner;

begin
  Application.Initialize;
  TyRegisterBuiltinThemes;
  // the application's theme, fixed for the whole run; tests that change the mode put it back
  TyDefaultController.ThemeName := 'default';
  TyDefaultController.Mode := 'light';
  App := TTyTestRunner.Create(nil);
  App.Initialize;
  App.Title := 'TyReader tests';
  App.Run;
  App.Free;
end.
