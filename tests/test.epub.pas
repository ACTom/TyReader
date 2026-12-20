unit test.epub;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, zipper, zstream,
  tyreader.encoding, tyreader.formats, tyreader.toc, tyreader.formats.epub, test.support;

type
  TEpubEntry = record
    Name, Data: string;
  end;

  TEpubTest = class(TTestCase)
  private
    FDir: string;
    FNames: TStringList;
    FEntries: array of TEpubEntry;
    procedure Put(const AName, AData: UnicodeString);
    { Zips the entries put so far (after a stored mimetype) into AName; forgets them. }
    function Build(const AName: string): string;
    function Import(out AContent: TBookContent): TLoadError;
    function ImportFile(const AFileName: string; out AContent: TBookContent): TLoadError;
    procedure AssertBad(const AMsg: string);
    procedure AssertText(const AMsg: string; const AExpected: UnicodeString;
      const AContent: TBookContent);
    procedure AssertChapter(const AMsg: string; const AContent: TBookContent; AIndex: Integer;
      const ATitle: UnicodeString; APosition: Integer);
    { container -> OEBPS/content.opf; c1..c3 in OEBPS/Text with an NCX titling each. }
    procedure PutThreeChapters(const ABody2: UnicodeString;
      const ABody1: UnicodeString = '<p>甲甲。</p>'; const ABody3: UnicodeString = '<p>丙丙。</p>');
    { Patches the zip AFileName: both its headers of ATarget say the entry unpacks to ASize. }
    procedure LieAboutSize(const AFileName, ATarget: string; ASize: LongWord);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Epub2WithNcx;
    procedure Epub3WithNav;
    procedure MarkupBecomesParagraphs;
    procedure StrayQuoteLosesNothing;
    procedure HeadingsWhenThereIsNoToc;
    procedure MissingSpineDocumentIsSkipped;
    procedure NotAZip;
    procedure NoContainer;
    procedure OpfMissingOrBroken;
    procedure EmptySpine;
    procedure EncryptedSpineDocument;
    procedure EncryptedFontsStillLoad;
    procedure NoTextAtAll;
    procedure OversizedEntryIsMissing;
    procedure EntryLyingAboutItsSizeIsMissing;
    procedure OversizedXmlIsMissing;
    procedure BookBudgetStopsTheReading;
    procedure EntityDeclarationsAreRefused;
    procedure LoadBookPicksEpubInAnyCase;
    procedure ExtensionsListUmdThenEpub;
  end;

implementation

const
  cNcxType = 'application/x-dtbncx+xml';

function ContainerXml(const AOpfPath: UnicodeString): UnicodeString;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>'#10
    + '<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
    + '<rootfiles><rootfile full-path="' + AOpfPath
    + '" media-type="application/oebps-package+xml"/></rootfiles></container>';
end;

function Xhtml(const ATitle, ABody: UnicodeString): UnicodeString;
begin
  Result := '<?xml version="1.0" encoding="utf-8"?>'#10'<!DOCTYPE html>'#10
    + '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>' + ATitle + '</title>'
    + '<link rel="stylesheet" href="../Styles/s.css" type="text/css"/></head>'#10
    + '<body>' + ABody + '</body></html>';
end;

function Item(const AId, AHref: UnicodeString;
  const AType: UnicodeString = 'application/xhtml+xml'; const AProps: UnicodeString = ''): UnicodeString;
begin
  Result := '<item id="' + AId + '" href="' + AHref + '" media-type="' + AType + '"';
  if AProps <> '' then
    Result := Result + ' properties="' + AProps + '"';
  Result := Result + '/>';
end;

function ItemRef(const AId: UnicodeString): UnicodeString;
begin
  Result := '<itemref idref="' + AId + '"/>';
end;

function Opf(const AManifest, ASpine: UnicodeString;
  const ASpineAttrs: UnicodeString = ''): UnicodeString;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>'#10
    + '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">'
    + '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>书</dc:title></metadata>'
    + '<manifest>' + AManifest + '</manifest><spine' + ASpineAttrs + '>' + ASpine + '</spine>'
    + '</package>';
end;

function NavPoint(const ALabel, ASrc: UnicodeString;
  const AInner: UnicodeString = ''): UnicodeString;
begin
  Result := '<navPoint id="p' + UnicodeString(IntToStr(Length(ASrc))) + '"><navLabel><text>' + ALabel
    + '</text></navLabel><content src="' + ASrc + '"/>' + AInner + '</navPoint>';
end;

function Ncx(const ANavPoints: UnicodeString; const ADoctype: UnicodeString = ''): UnicodeString;
var
  Doctype: UnicodeString;
begin
  Doctype := ADoctype;
  if Doctype = '' then
    Doctype := '<!DOCTYPE ncx PUBLIC "-//NISO//DTD ncx 2005-1//EN" '
      + '"http://www.daisy.org/z3986/2005/ncx-2005-1.dtd">';
  Result := '<?xml version="1.0" encoding="UTF-8"?>'#10 + Doctype + #10
    + '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">'
    + '<head><meta name="dtb:uid" content="x"/></head><docTitle><text>书</text></docTitle>'
    + '<navMap>' + ANavPoints + '</navMap></ncx>';
end;

function Repeated(const S: UnicodeString; ACount: Integer): UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ACount do
    Result := Result + S;
end;

procedure TEpubTest.SetUp;
begin
  FDir := TestDataRoot + 'epub' + PathDelim;
  ForceDirectories(FDir);
  FNames := TStringList.Create;
  FEntries := nil;
end;

procedure TEpubTest.TearDown;
var
  I: Integer;
begin
  EpubMaxEntryBytes := 100 * 1024 * 1024;
  EpubMaxXmlBytes := 8 * 1024 * 1024;
  EpubMaxBookBytes := 200 * 1024 * 1024;
  for I := 0 to FNames.Count - 1 do
    DeleteFile(FNames[I]);
  FNames.Free;
  RemoveDir(FDir);
end;

procedure TEpubTest.Put(const AName, AData: UnicodeString);
var
  N: Integer;
begin
  N := Length(FEntries);
  SetLength(FEntries, N + 1);
  FEntries[N].Name := UTF8Encode(AName);
  FEntries[N].Data := UTF8Encode(AData);
end;

function TEpubTest.Build(const AName: string): string;
var
  Z: TZipper;
  Streams: TList;
  S: TStringStream;
  I: Integer;
begin
  Result := FDir + AName;
  DeleteFile(Result);
  Streams := TList.Create;
  Z := TZipper.Create;
  try
    Z.FileName := Result;
    Z.UseLanguageEncoding := True;
    S := TStringStream.Create('application/epub+zip');
    Streams.Add(S);
    Z.Entries.AddFileEntry(S, 'mimetype').CompressionLevel := clnone;
    for I := 0 to High(FEntries) do
    begin
      S := TStringStream.Create(FEntries[I].Data);
      Streams.Add(S);
      Z.Entries.AddFileEntry(S, FEntries[I].Name);
    end;
    Z.ZipAllFiles;
  finally
    Z.Free;
    for I := 0 to Streams.Count - 1 do
      TObject(Streams[I]).Free;
    Streams.Free;
  end;
  FEntries := nil;
  if FNames.IndexOf(Result) < 0 then
    FNames.Add(Result);
end;

{ Straight to the importer: anything it raised would fail the test. }
function TEpubTest.ImportFile(const AFileName: string; out AContent: TBookContent): TLoadError;
begin
  Result := ImportEpub(AFileName, beAuto, AContent);
end;

function TEpubTest.Import(out AContent: TBookContent): TLoadError;
begin
  Result := ImportFile(Build('book.epub'), AContent);
end;

procedure TEpubTest.AssertBad(const AMsg: string);
var
  C: TBookContent;
begin
  AssertTrue(AMsg, Import(C) = leBadFormat);
end;

procedure TEpubTest.AssertText(const AMsg: string; const AExpected: UnicodeString;
  const AContent: TBookContent);
begin
  AssertEquals(AMsg, UTF8Encode(AExpected), UTF8Encode(AContent.Text));
end;

procedure TEpubTest.AssertChapter(const AMsg: string; const AContent: TBookContent;
  AIndex: Integer; const ATitle: UnicodeString; APosition: Integer);
begin
  AssertTrue(AMsg + ': chapter ' + IntToStr(AIndex) + ' exists', AIndex < Length(AContent.Chapters));
  AssertEquals(AMsg + ': title ' + IntToStr(AIndex), UTF8Encode(ATitle),
    UTF8Encode(AContent.Chapters[AIndex].Title));
  AssertEquals(AMsg + ': position ' + IntToStr(AIndex), APosition, AContent.Chapters[AIndex].Position);
end;

procedure TEpubTest.PutThreeChapters(const ABody2: UnicodeString; const ABody1: UnicodeString;
  const ABody3: UnicodeString);
begin
  Put('META-INF/container.xml', ContainerXml('OEBPS/content.opf'));
  Put('OEBPS/content.opf', Opf(Item('ncx', 'toc.ncx', cNcxType) + Item('c1', 'Text/c1.xhtml')
    + Item('c2', 'Text/c2.xhtml') + Item('c3', 'Text/c3.xhtml'),
    ItemRef('c1') + ItemRef('c2') + ItemRef('c3'), ' toc="ncx"'));
  Put('OEBPS/toc.ncx', Ncx(NavPoint('一', 'Text/c1.xhtml') + NavPoint('二', 'Text/c2.xhtml')
    + NavPoint('三', 'Text/c3.xhtml')));
  Put('OEBPS/Text/c1.xhtml', Xhtml('1', ABody1));
  if ABody2 <> '' then
    Put('OEBPS/Text/c2.xhtml', Xhtml('2', ABody2));
  Put('OEBPS/Text/c3.xhtml', Xhtml('3', ABody3));
end;

{ An OPF in a folder, with prefixed names; a percent-encoded href; navPoints with a fragment
  and one nested in another for the same file (the first title wins). }
procedure TEpubTest.Epub2WithNcx;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('OEBPS/content.opf'));
  Put('OEBPS/content.opf', '<?xml version="1.0" encoding="UTF-8"?>'#10
    + '<opf:package xmlns:opf="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="u">'
    + '<opf:manifest>'
    + '<opf:item id="ncx" href="toc.ncx" media-type="' + cNcxType + '"/>'
    + '<opf:item id="css" href="Styles/s.css" media-type="text/css"/>'
    + '<opf:item id="c1" href="Text/c1.xhtml" media-type="application/xhtml+xml"/>'
    + '<opf:item id="c2" href="Text/%E7%AC%AC%E4%BA%8C%20%E7%AB%A0.xhtml"'
    + ' media-type="application/xhtml+xml"/>'
    + '</opf:manifest>'
    + '<opf:spine toc="ncx"><opf:itemref idref="c1"/><opf:itemref idref="c2"/></opf:spine>'
    + '</opf:package>');
  Put('OEBPS/toc.ncx', Ncx(
    NavPoint('Chapter One', 'Text/c1.xhtml', NavPoint('Section', 'Text/c1.xhtml#s1'))
    + NavPoint('  Chapter'#10'  Two ', 'Text/%E7%AC%AC%E4%BA%8C%20%E7%AB%A0.xhtml#top')));
  Put('OEBPS/Styles/s.css', 'p { margin: 0 }');
  Put('OEBPS/Text/c1.xhtml', Xhtml('一', '<h1>第一章 起</h1>'#10'<p>甲乙。</p><p id="s1">戊。</p>'));
  Put('OEBPS/Text/第二 章.xhtml', Xhtml('二', '<h1 id="top">第二章 承</h1><p>丙丁。</p>'));
  AssertTrue(Import(C) = leNone);
  AssertText('text', '第一章 起'#10'甲乙。'#10'戊。'#10'第二章 承'#10'丙丁。', C);
  AssertTrue('UTF-8', C.Encoding = beUTF8);
  AssertTrue('the format fixes the encoding', C.FixedEncoding);
  AssertEquals('one chapter a file', 2, Length(C.Chapters));
  AssertChapter('ncx', C, 0, 'Chapter One', 0);
  AssertChapter('ncx', C, 1, 'Chapter Two', 13);
end;

{ The nav document sits in a folder of its own: its hrefs are relative to it. The toc nav is
  read, not the landmarks before it. }
procedure TEpubTest.Epub3WithNav;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('EPUB/package.opf'));
  Put('EPUB/package.opf', Opf(Item('c1', 'text/c1.xhtml') + Item('c2', 'text/c2.xhtml')
    + Item('nav', 'nav/toc.xhtml', 'application/xhtml+xml', 'scripted nav'),
    ItemRef('c1') + ItemRef('c2')));
  Put('EPUB/nav/toc.xhtml', '<?xml version="1.0" encoding="UTF-8"?>'#10'<!DOCTYPE html>'#10
    + '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">'
    + '<head><title>目录</title></head><body>'
    + '<nav epub:type="landmarks"><ol><li><a href="../text/c2.xhtml">Landmark</a></li></ol></nav>'
    + '<nav epub:type="toc" id="toc"><h1>目录</h1><ol>'
    + '<li><a href="../text/c1.xhtml">卷一 <span>开篇</span></a></li>'
    + '<li><a href="../text/c2.xhtml#p3">卷二</a></li>'
    + '</ol></nav></body></html>');
  Put('EPUB/text/c1.xhtml', Xhtml('一', '<section><h1>开篇</h1><p>一一。</p></section>'));
  Put('EPUB/text/c2.xhtml', Xhtml('二', '<p>二二。</p><p id="p3">三三。</p>'));
  AssertTrue(Import(C) = leNone);
  AssertText('text', '开篇'#10'一一。'#10'二二。'#10'三三。', C);
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('nav', C, 0, '卷一 开篇', 0);
  AssertChapter('nav', C, 1, '卷二', 7);
end;

procedure TEpubTest.MarkupBecomesParagraphs;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ItemRef('c1')));
  Put('c1.xhtml', Xhtml('不出现的标题',
    '<p>甲&nbsp;乙&#x4E2D;&#20013;&amp;&lt;&gt;&quot;&apos;&unknown;&#xZZ;&amp</p>'#10
    + '<p>第一行<br/>第二行<br>第三行</p>'
    + '<div>外<div>内</div>后</div>'
    + '<script type="text/javascript">var hidden = "<p>脚本</p>";</script>'
    + '<p>  多个   空白'#13#10#9'  合并 '#9'</p>'
    + '<!-- <p>注释</p> -->'
    + '<p><span class="a">行</span>内<b>标签</b><img src="x.png" alt="图"/></p>'
    + '<p>   </p><p></p>'
    + '<style type="text/css">p { color: red }</style>'
    + '<p title="a > b">a &lt;b&gt; c</p>'
    + '<blockquote>引</blockquote><ul><li>一</li><li>二</li></ul><hr/>'
    + '<table><tr><td>格</td><td>子</td></tr></table><pre>预  排</pre>'));
  AssertTrue(Import(C) = leNone);
  AssertText('text', '甲'#$A0'乙中中&<>"''&unknown;&#xZZ;&amp'#10
    + '第一行'#10'第二行'#10'第三行'#10
    + '外'#10'内'#10'后'#10
    + '多个 空白 合并'#10
    + '行内标签'#10
    + 'a <b> c'#10
    + '引'#10'一'#10'二'#10'格子'#10'预 排', C);
end;

{ Review M3: a quote opens a value only right after '='; one that never closes before the next
  tag ends its tag at the first '>' after it. Nothing after a stray quote is lost. }
procedure TEpubTest.StrayQuoteLosesNothing;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ItemRef('c1')));
  Put('c1.xhtml', Xhtml('1', '<p>one</p><p title=it''s>two</p><p>three</p>'
    + '<p data-x "y>four</p><p a=b"c>five</p>'
    + '<p class="open>six</p><p title = ''it"s'' id= "z">seven</p><p>eight</p>'
    + '<p title="eight>nine'));
  AssertTrue(Import(C) = leNone);
  AssertText('text', 'one'#10'two'#10'three'#10'four'#10'five'#10'six'#10'seven'#10'eight'#10'nine', C);
end;

procedure TEpubTest.HeadingsWhenThereIsNoToc;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', Opf(Item('c1', 'c1.xhtml') + Item('c2', 'c2.xhtml') + Item('c3', 'c3.xhtml')
    + Item('c4', 'c4.xhtml'), ItemRef('c1') + ItemRef('c2') + ItemRef('c3') + ItemRef('c4')));
  // the first h1-h3 that has words, wherever it is
  Put('c1.xhtml', Xhtml('标题一', '<p>前言</p><h3><img src="a.png"/></h3><h2>  标题'#10'  甲 </h2>'
    + '<h1>后来的</h1>'));
  // no heading: the <title>
  Put('c2.xhtml', Xhtml(' 标题&amp;乙 ', '<h4>小标题</h4><p>乙</p>'));
  // neither: no chapter
  Put('c3.xhtml', Xhtml('', '<p>丙</p>'));
  Put('c4.xhtml', Xhtml('丁', '<h1>丁章</h1>'));
  AssertTrue(Import(C) = leNone);
  AssertText('text', '前言'#10'标题 甲'#10'后来的'#10'小标题'#10'乙'#10'丙'#10'丁章', C);
  AssertEquals(3, Length(C.Chapters));
  AssertChapter('headings', C, 0, '标题 甲', 0);
  AssertChapter('headings', C, 1, '标题&乙', 12);
  AssertChapter('headings', C, 2, '丁章', 20);
end;

procedure TEpubTest.MissingSpineDocumentIsSkipped;
var
  C: TBookContent;
begin
  PutThreeChapters('');
  AssertTrue(Import(C) = leNone);
  AssertText('text', '甲甲。'#10'丙丙。', C);
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('missing', C, 0, '一', 0);
  AssertChapter('missing', C, 1, '三', 4);
end;

procedure TEpubTest.NotAZip;
var
  C: TBookContent;
  S: TStringStream;
  Name: string;
begin
  Name := FDir + 'plain.epub';
  FNames.Add(Name);
  S := TStringStream.Create('this is no zip at all');
  try
    S.SaveToFile(Name);
  finally
    S.Free;
  end;
  AssertTrue('text', ImportFile(Name, C) = leBadFormat);
  S := TStringStream.Create('');
  try
    S.SaveToFile(Name);
  finally
    S.Free;
  end;
  AssertTrue('empty', ImportFile(Name, C) = leBadFormat);
end;

procedure TEpubTest.NoContainer;
begin
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ItemRef('c1')));
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('no container');
  Put('META-INF/container.xml', '<?xml version="1.0"?><container><rootfiles/></container>');
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ItemRef('c1')));
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('no rootfile');
  Put('META-INF/container.xml', '<container><rootfiles><rootfile full-path="content.opf">');
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ItemRef('c1')));
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('a broken container');
end;

procedure TEpubTest.OpfMissingOrBroken;
begin
  Put('META-INF/container.xml', ContainerXml('OEBPS/content.opf'));
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('no OPF');
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', '<package><manifest><item id="c1" href="c1.xhtml"></manifest>');
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('a broken OPF');
end;

procedure TEpubTest.EmptySpine;
begin
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', Opf(Item('c1', 'c1.xhtml'), ''));
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('empty spine');
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', '<?xml version="1.0"?><package><manifest>' + Item('c1', 'c1.xhtml')
    + '</manifest></package>');
  Put('c1.xhtml', Xhtml('1', '<p>甲</p>'));
  AssertBad('no spine');
end;

{ An encryption.xml: one EncryptedData for each URI, with the given algorithm. }
function EncryptionXml(const AUris, AAlgorithms: array of UnicodeString): UnicodeString;
var
  I: Integer;
begin
  Result := '<?xml version="1.0"?>'
    + '<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"'
    + ' xmlns:enc="http://www.w3.org/2001/04/xmlenc#">';
  for I := 0 to High(AUris) do
    Result := Result + '<enc:EncryptedData><enc:EncryptionMethod Algorithm="' + AAlgorithms[I]
      + '"/><enc:CipherData><enc:CipherReference URI="' + AUris[I] + '"/></enc:CipherData>'
      + '</enc:EncryptedData>';
  Result := Result + '</encryption>';
end;

const
  cIdpfFonts = 'http://www.idpf.org/2008/embedding';
  cAdobeFonts = 'http://ns.adobe.com/pdf/enc#RC';
  cAes = 'http://www.w3.org/2001/04/xmlenc#aes128-cbc';

{ A document the spine reads is encrypted: no text to give. The URI is resolved like an href
  (percent-decoded, '.' folded), against the container's root. }
procedure TEpubTest.EncryptedSpineDocument;
begin
  PutThreeChapters('<p>乙</p>');
  Put('META-INF/encryption.xml', EncryptionXml(['OEBPS/Fonts/a.ttf', 'OEBPS/Text/c1.xhtml'],
    [cIdpfFonts, cAes]));
  AssertBad('a spine document encrypted');
  PutThreeChapters('<p>乙</p>');
  Put('META-INF/encryption.xml', EncryptionXml(['OEBPS/Text/./c%32.xhtml'], [cAes]));
  AssertBad('the same, its URI written otherwise');
end;

{ Obfuscated fonts (and other entries the spine does not read) leave the text readable. }
procedure TEpubTest.EncryptedFontsStillLoad;
var
  C: TBookContent;
begin
  PutThreeChapters('<p>乙</p>');
  Put('OEBPS/Fonts/a.ttf', 'not really a font');
  Put('OEBPS/Fonts/b.otf', 'nor this');
  Put('OEBPS/Images/c.png', 'nor a picture');
  Put('META-INF/encryption.xml', EncryptionXml(['OEBPS/Fonts/a.ttf', '/OEBPS/Fonts/b.otf',
    'OEBPS/Images/c.png'], [cIdpfFonts, cAdobeFonts, cAes]));
  AssertTrue(Import(C) = leNone);
  AssertText('text', '甲甲。'#10'乙'#10'丙丙。', C);
  AssertEquals(3, Length(C.Chapters));
end;

procedure TEpubTest.NoTextAtAll;
begin
  PutThreeChapters('<p><img src="a.png"/></p>', '<div> </div>', '<p>&#32;</p>');
  AssertBad('no text');
end;

procedure TEpubTest.OversizedEntryIsMissing;
var
  C: TBookContent;
begin
  EpubMaxEntryBytes := 3000;
  PutThreeChapters('<p>' + Repeated('乙', 1200) + '</p>');
  AssertTrue(Import(C) = leNone);
  AssertText('the big one is left out', '甲甲。'#10'丙丙。', C);
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('oversized', C, 1, '三', 4);
end;

procedure TEpubTest.LieAboutSize(const AFileName, ATarget: string; ASize: LongWord);
var
  Bytes: RawByteString;
  S: TFileStream;
  I, Patched: Integer;

  function U16At(P: Integer): Integer;
  begin
    Result := Byte(Bytes[P]) or (Byte(Bytes[P + 1]) shl 8);
  end;

  procedure SetU32At(P: Integer; AValue: LongWord);
  begin
    Bytes[P] := Chr(AValue and $FF);
    Bytes[P + 1] := Chr((AValue shr 8) and $FF);
    Bytes[P + 2] := Chr((AValue shr 16) and $FF);
    Bytes[P + 3] := Chr(AValue shr 24);
  end;

begin
  S := TFileStream.Create(AFileName, fmOpenRead);
  try
    SetLength(Bytes, S.Size);
    S.ReadBuffer(Bytes[1], Length(Bytes));
  finally
    S.Free;
  end;
  Patched := 0;
  for I := 1 to Length(Bytes) - 46 do
    if (Bytes[I] = 'P') and (Bytes[I + 1] = 'K') then
    begin
      // local header: size at 22, name at 30; central header: size at 24, name at 46
      if (Bytes[I + 2] = #3) and (Bytes[I + 3] = #4) and (U16At(I + 26) = Length(ATarget))
        and (Copy(Bytes, I + 30, Length(ATarget)) = ATarget) then
      begin
        SetU32At(I + 22, ASize);
        Inc(Patched);
      end
      else if (Bytes[I + 2] = #1) and (Bytes[I + 3] = #2) and (U16At(I + 28) = Length(ATarget))
        and (Copy(Bytes, I + 46, Length(ATarget)) = ATarget) then
      begin
        SetU32At(I + 24, ASize);
        Inc(Patched);
      end;
    end;
  AssertEquals('both headers patched', 2, Patched);
  S := TFileStream.Create(AFileName, fmCreate);
  try
    S.WriteBuffer(Bytes[1], Length(Bytes));
  finally
    S.Free;
  end;
end;

{ The zip's directory says 10 bytes; unpacking finds more than the limit and stops there. }
procedure TEpubTest.EntryLyingAboutItsSizeIsMissing;
var
  C: TBookContent;
  Name: string;
begin
  EpubMaxEntryBytes := 3000;
  PutThreeChapters('<p>' + Repeated('乙', 1200) + '</p>');
  Name := Build('liar.epub');
  LieAboutSize(Name, 'OEBPS/Text/c2.xhtml', 10);
  AssertTrue(ImportFile(Name, C) = leNone);
  AssertText('the liar is left out', '甲甲。'#10'丙丙。', C);
end;

{ Review I2: laz2 builds the whole tree of an XML entry, so those have a far lower limit than
  documents (EpubMaxXmlBytes). An NCX over it is treated as missing: the headings are used.
  A spine document over it is still read. }
procedure TEpubTest.OversizedXmlIsMissing;
var
  C: TBookContent;

  procedure PutBook;
  begin
    Put('META-INF/container.xml', ContainerXml('OEBPS/content.opf'));
    Put('OEBPS/content.opf', Opf(Item('ncx', 'toc.ncx', cNcxType) + Item('c1', 'Text/c1.xhtml')
      + Item('c2', 'Text/c2.xhtml'), ItemRef('c1') + ItemRef('c2'), ' toc="ncx"'));
    // two real navPoints, then many for no file
    Put('OEBPS/toc.ncx', Ncx(NavPoint('一', 'Text/c1.xhtml') + NavPoint('二', 'Text/c2.xhtml')
      + Repeated(NavPoint('无', 'Text/none.xhtml'), 100)));
    Put('OEBPS/Text/c1.xhtml', Xhtml('1', '<h1>第一章</h1><p>甲</p>'));
    Put('OEBPS/Text/c2.xhtml', Xhtml('2', '<h1>第二章</h1><p>' + Repeated('乙', 2000) + '</p>'));
  end;

begin
  AssertEquals('the limit', 8 * 1024 * 1024, EpubMaxXmlBytes);
  PutBook;
  AssertTrue(Import(C) = leNone);
  AssertChapter('under the limit, the NCX', C, 1, '二', 6);
  PutBook;
  AssertTrue('fixture: the NCX is over the lowered limit, the OPF under it',
    (Length(FEntries[2].Data) > 4000) and (Length(FEntries[1].Data) < 4000));
  AssertTrue('fixture: so is the second document', Length(FEntries[4].Data) > 4000);
  EpubMaxXmlBytes := 4000;
  AssertTrue(Import(C) = leNone);
  AssertEquals(2, Length(C.Chapters));
  AssertChapter('the NCX left out', C, 0, '第一章', 0);
  AssertChapter('the NCX left out', C, 1, '第二章', 6);
  AssertEquals('the big document is read', 6 + 4 + 2000, Length(C.Text));
end;

{ The bytes the whole book may unpack (EpubMaxBookBytes), every entry counted. Once they are
  spent no further spine document is read, small ones neither; what was read is kept. }
procedure TEpubTest.BookBudgetStopsTheReading;
var
  C: TBookContent;
  Name: string;

  { The bytes of the entries put so far, the last AWithout of them left out. }
  function PutBytes(AWithout: Integer): Int64;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 0 to High(FEntries) - AWithout do
      Inc(Result, Length(FEntries[I].Data));
  end;

  procedure PutBook;
  begin
    Put('META-INF/container.xml', ContainerXml('OEBPS/content.opf'));
    Put('OEBPS/content.opf', Opf(Item('c1', 'Text/c1.xhtml') + Item('c2', 'Text/c2.xhtml')
      + Item('c3', 'Text/c3.xhtml') + Item('c4', 'Text/c4.xhtml'),
      ItemRef('c1') + ItemRef('c2') + ItemRef('c3') + ItemRef('c4')));
    Put('OEBPS/Text/c1.xhtml', Xhtml('1', '<p>' + Repeated('甲', 600) + '</p>'));
    Put('OEBPS/Text/c2.xhtml', Xhtml('2', '<p>' + Repeated('乙', 600) + '</p>'));
    Put('OEBPS/Text/c3.xhtml', Xhtml('3', '<p>' + Repeated('丙', 600) + '</p>'));
    Put('OEBPS/Text/c4.xhtml', Xhtml('4', '<p>丁</p>'));
  end;

begin
  AssertEquals('the budget: twice an entry''s limit', 2 * EpubMaxEntryBytes, EpubMaxBookBytes);
  PutBook;
  AssertTrue(Import(C) = leNone);
  AssertText('all of it within the budget', Repeated('甲', 600) + #10 + Repeated('乙', 600) + #10
    + Repeated('丙', 600) + #10'丁', C);
  // the budget ends half way through c3: c3 is not read, nor the small c4 after it
  PutBook;
  EpubMaxBookBytes := PutBytes(2) + Length(FEntries[4].Data) div 2;
  AssertTrue('fixture: c4 alone would fit in what is left',
    Length(FEntries[5].Data) < Length(FEntries[4].Data) div 2);
  AssertTrue(Import(C) = leNone);
  AssertText('what was read is kept', Repeated('甲', 600) + #10 + Repeated('乙', 600), C);
  // spent before the first document: no text
  PutBook;
  EpubMaxBookBytes := PutBytes(4) + 100;
  AssertBad('nothing read');
  // c3 says 10 bytes: unpacking it spends what is left, and the small c4 is not read either
  PutBook;
  EpubMaxBookBytes := PutBytes(2) + Length(FEntries[4].Data) div 2;
  Name := Build('liar.epub');
  LieAboutSize(Name, 'OEBPS/Text/c3.xhtml', 10);
  AssertTrue(ImportFile(Name, C) = leNone);
  AssertText('a lying size spends the budget too', Repeated('甲', 600) + #10 + Repeated('乙', 600), C);
end;

{ An entity declared in an NCX could be referenced a billion times over; such XML is not
  read at all, and the chapters come from the headings. }
procedure TEpubTest.EntityDeclarationsAreRefused;
var
  C: TBookContent;
begin
  Put('META-INF/container.xml', ContainerXml('content.opf'));
  Put('content.opf', Opf(Item('ncx', 'toc.ncx', cNcxType) + Item('c1', 'c1.xhtml'),
    ItemRef('c1'), ' toc="ncx"'));
  Put('toc.ncx', Ncx(NavPoint('&b;', 'c1.xhtml'), '<!DOCTYPE ncx [<!ENTITY a "aaaaaaaaaa">'
    + '<!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;">]>'));
  Put('c1.xhtml', Xhtml('1', '<h1>标题</h1><p>甲</p>'));
  AssertTrue(Import(C) = leNone);
  AssertEquals(1, Length(C.Chapters));
  AssertChapter('refused', C, 0, '标题', 0);
end;

procedure TEpubTest.LoadBookPicksEpubInAnyCase;
var
  C: TBookContent;
begin
  PutThreeChapters('<p>乙乙。</p>');
  AssertTrue(LoadBook(Build('B.EPUB'), beGBK, C) = leNone);
  AssertText('text', '甲甲。'#10'乙乙。'#10'丙丙。', C);
  AssertTrue(C.FixedEncoding);
  AssertTrue('the format''s encoding, not the one asked for', C.Encoding = beUTF8);
  AssertEquals(3, Length(C.Chapters));
end;

procedure TEpubTest.ExtensionsListUmdThenEpub;
var
  Exts: TStringArray;
begin
  Exts := BookExtensions;
  AssertEquals(3, Length(Exts));
  AssertEquals('.txt', Exts[0]);
  AssertEquals('.umd', Exts[1]);
  AssertEquals('.epub', Exts[2]);
end;

initialization
  RegisterTest(TEpubTest);
end.
