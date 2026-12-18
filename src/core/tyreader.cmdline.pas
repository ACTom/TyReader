unit tyreader.cmdline;

{$mode objfpc}{$H+}

interface

{ Reads the program's arguments. ADataDir is the value of the last '--data-dir=<value>'
  ('' when there is none or it is empty); ABook is the first non-empty argument that does
  not start with '-' ('' when there is none). Other '-' arguments are ignored. Paths are
  returned as given. }
procedure ParseCommandLine(const AArgs: array of string; out ADataDir, ABook: string);

implementation

const
  DataDirSwitch = '--data-dir=';

procedure ParseCommandLine(const AArgs: array of string; out ADataDir, ABook: string);
var
  I: Integer;
begin
  ADataDir := '';
  ABook := '';
  for I := 0 to High(AArgs) do
    if Copy(AArgs[I], 1, Length(DataDirSwitch)) = DataDirSwitch then
      ADataDir := Copy(AArgs[I], Length(DataDirSwitch) + 1, MaxInt)
    else if (AArgs[I] <> '') and (AArgs[I][1] <> '-') and (ABook = '') then
      ABook := AArgs[I];
end;

end.
