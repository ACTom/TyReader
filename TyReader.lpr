program TyReader;

{$mode objfpc}{$H+}
{$R *.res}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms,
  tyControls.BuiltinThemes,
  tyreader.mainform;

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  {$PUSH}{$WARN 5044 OFF}
  Application.MainFormOnTaskBar := True;
  {$POP}
  Application.Title := 'TyReader';
  Application.Initialize;
  TyRegisterBuiltinThemes;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
