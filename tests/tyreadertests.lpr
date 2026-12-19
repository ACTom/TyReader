program tyreadertests;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, consoletestrunner,
  tyControls.BuiltinThemes, tyControls.Controller,
  tyreader.paths, tyreader.formats.umd, tyreader.formats.epub, test.support,
  test.smoke, test.encoding, test.formats, test.textdoc, test.toc, test.layout, test.pager, test.settings,
  test.bookshelf, test.session, test.view, test.mainform, test.cmdline, test.settingsform, test.search, test.tocrulesform, test.lang, test.commands, test.copyform,
  test.umd, test.epub, test.hanconv, test.speech, test.platform;

type
  TTyTestRunner = class(consoletestrunner.TTestRunner)
  end;

var
  App: TTyTestRunner;

begin
  Application.Initialize;
  // no test may reach the user's real data directory
  OverrideDataDir(TestDataRoot);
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
