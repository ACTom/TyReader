unit tyreader.glide;

{$mode objfpc}{$H+}{$modeswitch advancedrecords}

{ How far the page shown is from the place it is going to. A move of the page is made at once;
  only the picture catches up, fast first and slower at the end, so whatever asks for the place
  meanwhile gets the final one, and moves made one on another simply add up. }

interface

type
  TGlide = record
  private
    FRest: Double;
  public
    { The page moved ADelta px down the book, seen from where it was; the picture is ALimit px
      behind at most. }
    procedure Add(ADelta, ALimit: Double);
    { ASeconds later. }
    procedure Step(ASeconds: Double);
    { The picture is at the place. }
    procedure Stop;
    function Moving: Boolean;
    { px still to go: positive while the picture is above the place. }
    property Rest: Double read FRest;
  end;

implementation

const
  Tau = 0.075;     // seconds in which the distance falls to 1/e: 0.3 s to the last pixel or so
  Arrived = 0.5;   // px

procedure TGlide.Add(ADelta, ALimit: Double);
begin
  FRest := FRest + ADelta;
  if FRest > ALimit then
    FRest := ALimit
  else if FRest < -ALimit then
    FRest := -ALimit;
end;

procedure TGlide.Step(ASeconds: Double);
begin
  if ASeconds > 0 then
    FRest := FRest * Exp(-ASeconds / Tau);
  if Abs(FRest) < Arrived then
    FRest := 0;
end;

procedure TGlide.Stop;
begin
  FRest := 0;
end;

function TGlide.Moving: Boolean;
begin
  Result := FRest <> 0;
end;

end.
