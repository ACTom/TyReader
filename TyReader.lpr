program TyReader;

{$mode objfpc}{$H+}
{$R *.res}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, SysUtils, Forms,
  tyControls.BuiltinThemes,
  tyreader.cmdline, tyreader.paths, tyreader.formats.umd, tyreader.formats.epub,
  tyreader.lang, tyreader.mainform;

var
  Args: array of string;
  DataDir, Book: string;
  I: Integer;

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  {$PUSH}{$WARN 5044 OFF}
  Application.MainFormOnTaskBar := True;
  {$POP}
  Application.Title := 'TyReader';
  Application.Initialize;
  // Chinese-only: the TyControls dialogs speak Chinese; without the file the English stays
  LoadTyControlsChinese(DefaultLanguagesDir);
  TyRegisterBuiltinThemes;
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  ParseCommandLine(Args, DataDir, Book);
  if DataDir <> '' then
    OverrideDataDir(ExpandFileName(DataDir));
  if Book <> '' then
    StartupBookPath := ExpandFileName(Book);
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
