unit tyreader.textring;

{$mode objfpc}{$H+}

{ The text of the page and a little above and below it, painted on one colour and kept: a long
  roll seen through a ring of rows. Scrolling shows other rows of it; only what comes in, or
  looks different from what is kept, is painted. Rows of the roll are counted in raster px from
  a place far above the book, so that they never turn negative. }

interface

uses
  Classes, SysUtils, Controls, BGRABitmap, BGRABitmapTypes, tyreader.platform.frames;

type
  { One strip of the roll: a line with the gap under it, the end marker, or nothing. Two strips
    with the same place, Id and marks look the same. }
  TRingStrip = record
    Top: Int64;
    Height: Integer;
    Id: Integer;            // whose it is: a line's start; negative for what is no line
    Marks: array[0..1] of record First, Last: Integer; end;   // the marked characters in it
  end;
  TRingStrips = array of TRingStrip;

  { Paints AStrips[AIndex] on ABitmap, which has its height and is filled with the ground. }
  TPaintStripEvent = procedure(ABitmap: TBGRABitmap; AIndex: Integer) of object;

  TTextRing = class
  private
    FRing: TPixelRing;
    // the text a quarter, a half and three quarters of a pixel further up, for slow scrolling
    FQuarters: array[1..3] of TPixelRing;
    FGround: TBGRAPixel;
    FKept: TRingStrips;       // no two of them share a row of the ring
    FStrip: TBGRABitmap;
    FPainted: Integer;
    FNoQuarters: Boolean;     // there was no memory for them once; not tried again
    function RowOf(AY: Int64): Integer; inline;
    procedure MixQuarters(ATop, ABottom: Int64);
    function Source(var AQuarter: Integer): TPixelRing;
    function GetWidth: Integer;
    function GetHeight: Integer;
    function GetHasQuarters: Boolean;
  public
    constructor Create(AWidth, AHeight: Integer; const AGround: TBGRAPixel);
    destructor Destroy; override;
    { Has AStrips, which follow one another without a gap and are no taller together than the
      ring, painted by APaint where they are not kept as they should look. }
    procedure Keep(const AStrips: TRingStrips; APaint: TPaintStripEvent);
    { Whether the text is kept between the pixels too, which takes four times the memory. }
    procedure SetQuarters(AOn: Boolean);
    { Copies the ARows rows from row AFrom of the roll, AQuarter quarters of a pixel further
      down it, straight to the window (False: not on this platform) or to rows ADestY .. of
      ABitmap, which has the ring's width. }
    function ShowIn(AControl: TWinControl; ADestY, ARows: Integer; AFrom: Int64;
      AQuarter: Integer): Boolean;
    procedure CopyTo(ABitmap: TBGRABitmap; ADestY, ARows: Integer; AFrom: Int64;
      AQuarter: Integer);
    property Width: Integer read GetWidth;
    property Height: Integer read GetHeight;
    property HasQuarters: Boolean read GetHasQuarters;
    { Strips painted so far; for the tests. }
    property Painted: Integer read FPainted;
  end;

implementation

uses
  Math;

{ AWeight / 256 of ABelow into the rest of AAbove, a row at a time. }
procedure MixRows(AAbove, ABelow, ADest: PBGRAPixel; ACount, AWeight: Integer);
var
  A, B, D: PLongWord;
  U, V, Rest, Weight: LongWord;
  I: Integer;
begin
  A := PLongWord(AAbove);
  B := PLongWord(ABelow);
  D := PLongWord(ADest);
  Weight := AWeight;
  Rest := 256 - Weight;
  for I := 1 to ACount do
  begin
    U := A^;
    V := B^;
    if U = V then
      D^ := U
    else   // two channels at a time
      D^ := (((U and $00FF00FF) * Rest + (V and $00FF00FF) * Weight) shr 8) and $00FF00FF
        or (((U shr 8) and $00FF00FF) * Rest + ((V shr 8) and $00FF00FF) * Weight) and $FF00FF00;
    Inc(A);
    Inc(B);
    Inc(D);
  end;
end;

function SameStrip(const A, B: TRingStrip): Boolean;
var
  I: Integer;
begin
  Result := (A.Top = B.Top) and (A.Id = B.Id) and (A.Height = B.Height);
  for I := Low(A.Marks) to High(A.Marks) do
    Result := Result and (A.Marks[I].First = B.Marks[I].First)
      and (A.Marks[I].Last = B.Marks[I].Last);
end;

constructor TTextRing.Create(AWidth, AHeight: Integer; const AGround: TBGRAPixel);
begin
  inherited Create;
  FGround := AGround;
  FRing := TPixelRing.Create(AWidth, AHeight);
end;

destructor TTextRing.Destroy;
begin
  SetQuarters(False);
  FRing.Free;
  FStrip.Free;
  inherited Destroy;
end;

function TTextRing.GetWidth: Integer;
begin
  Result := FRing.Width;
end;

function TTextRing.GetHeight: Integer;
begin
  Result := FRing.Height;
end;

function TTextRing.GetHasQuarters: Boolean;
begin
  Result := FQuarters[1] <> nil;
end;

function TTextRing.RowOf(AY: Int64): Integer;
begin
  Result := AY mod FRing.Height;
end;

{ The rows ATop .. ABottom - 1 of the pictures between the pixels, from the ring's. }
procedure TTextRing.MixQuarters(ATop, ABottom: Int64);
var
  Y: Int64;
  I: Integer;
  Above, Below: PBGRAPixel;
begin
  Y := ATop;
  while Y < ABottom do
  begin
    Above := FRing.Row(RowOf(Y));
    Below := FRing.Row(RowOf(Y + 1));
    for I := Low(FQuarters) to High(FQuarters) do
      MixRows(Above, Below, FQuarters[I].Row(RowOf(Y)), FRing.Width, I * 64);
    Inc(Y);
  end;
end;

procedure TTextRing.Keep(const AStrips: TRingStrips; APaint: TPaintStripEvent);
var
  Top, Bottom: Int64;
  I, J, N, Y: Integer;
  Found: Boolean;
begin
  if Length(AStrips) = 0 then
    Exit;
  Top := AStrips[0].Top;
  Bottom := AStrips[High(AStrips)].Top + AStrips[High(AStrips)].Height;
  // what the rows now written would run into is gone
  N := 0;
  for I := 0 to High(FKept) do
    if (FKept[I].Top >= Bottom - FRing.Height)
      and (FKept[I].Top + FKept[I].Height <= Top + FRing.Height) then
    begin
      FKept[N] := FKept[I];
      Inc(N);
    end;
  SetLength(FKept, N);
  for I := 0 to High(AStrips) do
  begin
    if AStrips[I].Height <= 0 then
      Continue;
    Found := False;
    N := 0;
    for J := 0 to High(FKept) do
      if SameStrip(FKept[J], AStrips[I]) then
      begin
        Found := True;
        FKept[N] := FKept[J];
        Inc(N);
      end
      else if (FKept[J].Top >= AStrips[I].Top + AStrips[I].Height)
        or (FKept[J].Top + FKept[J].Height <= AStrips[I].Top) then
      begin
        FKept[N] := FKept[J];
        Inc(N);
      end;
    SetLength(FKept, N);
    if Found then
      Continue;
    if (FStrip = nil) or (FStrip.Width <> FRing.Width) or (FStrip.Height <> AStrips[I].Height) then
    begin
      FreeAndNil(FStrip);
      FStrip := TBGRABitmap.Create(FRing.Width, AStrips[I].Height);
    end;
    FStrip.NoClip;
    FStrip.Fill(FGround);
    APaint(FStrip, I);
    Inc(FPainted);
    for Y := 0 to AStrips[I].Height - 1 do
      Move(FStrip.ScanLine[Y]^, FRing.Row(RowOf(AStrips[I].Top + Y))^,
        FRing.Width * SizeOf(TBGRAPixel));
    if HasQuarters then   // the row above mixes with this strip's first
      MixQuarters(AStrips[I].Top - 1, AStrips[I].Top + AStrips[I].Height);
    SetLength(FKept, N + 1);
    FKept[N] := AStrips[I];
  end;
end;

procedure TTextRing.SetQuarters(AOn: Boolean);
var
  I: Integer;
begin
  if (AOn = HasQuarters) or (AOn and FNoQuarters) then
    Exit;
  try
    if AOn then
      for I := Low(FQuarters) to High(FQuarters) do
        FQuarters[I] := TPixelRing.Create(FRing.Width, FRing.Height);
  except
    on EOutOfMemory do   // whole pixels will do
    begin
      FNoQuarters := True;
      AOn := False;
    end;
  end;
  if AOn then
    MixQuarters(0, FRing.Height)
  else
    for I := Low(FQuarters) to High(FQuarters) do
      FreeAndNil(FQuarters[I]);
end;

function TTextRing.Source(var AQuarter: Integer): TPixelRing;
begin
  if not HasQuarters then
    AQuarter := 0;
  if AQuarter = 0 then
    Result := FRing
  else
    Result := FQuarters[AQuarter];
end;

function TTextRing.ShowIn(AControl: TWinControl; ADestY, ARows: Integer; AFrom: Int64;
  AQuarter: Integer): Boolean;
begin
  Result := Source(AQuarter).ShowIn(AControl, ADestY, ARows, RowOf(AFrom));
end;

procedure TTextRing.CopyTo(ABitmap: TBGRABitmap; ADestY, ARows: Integer; AFrom: Int64;
  AQuarter: Integer);
var
  From: TPixelRing;
  Y: Integer;
begin
  From := Source(AQuarter);
  for Y := Max(0, -ADestY) to Min(ARows, ABitmap.Height - ADestY) - 1 do
    Move(From.Row(RowOf(AFrom + Y))^, ABitmap.ScanLine[ADestY + Y]^,
      FRing.Width * SizeOf(TBGRAPixel));
  ABitmap.InvalidateBitmap;
end;

end.
