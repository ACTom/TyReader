unit tyreader.copyform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls,
  tyControls.Form, tyControls.Memo, tyControls.Button;

type
  { The text of the page in view, to copy all of it or a part: what the page's copy command
    shows. It touches no clipboard: after 复制并关闭 (mrOk) the caller copies TextToCopy. }
  TCopyPageForm = class(TTyForm)
    WindowBar: TTyTitleBar;
    PageMemo: TTyMemo;
    CopyButton: TTyButton;
    CloseButton: TTyButton;
  public
    { AText has LF between its lines (TTyReaderView.PageText); they are shown broken by the
      platform's LineEnding, from the top, nothing selected. }
    procedure LoadText(const AText: UnicodeString);
    { UTF-8: what is selected, or the whole page when nothing is; lines broken by LineEnding. }
    function TextToCopy: string;
  end;

implementation

uses
  tyreader.textdoc;

{$R *.lfm}

{ The memo keeps the break of the text it is given: selections across lines have it too. }
procedure TCopyPageForm.LoadText(const AText: UnicodeString);
begin
  PageMemo.Text := UTF8Encode(WithLineEndings(AText));
end;

function TCopyPageForm.TextToCopy: string;
begin
  if PageMemo.SelLength > 0 then
    Result := PageMemo.SelText
  else
    Result := PageMemo.Text;
end;

end.
