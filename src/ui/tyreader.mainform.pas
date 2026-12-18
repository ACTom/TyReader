unit tyreader.mainform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms,
  tyControls.Form;

type
  { The title bar component is named TitleBar in the .lfm; it is reached
    through the inherited TTyForm.TitleBar property, so no field is declared
    here (a field of that name would clash with the property). }
  TMainForm = class(TTyForm)
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

initialization
  RegisterClass(TTyTitleBar);

end.
