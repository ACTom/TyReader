unit tyreader.mainform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms,
  tyControls.Form;

type
  TMainForm = class(TTyForm)
    WindowBar: TTyTitleBar;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

end.
