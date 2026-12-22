unit tyreader.strings;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  tyreader.commands;

resourcestring
  rsAppTitle = 'TyReader';
  rsEndOfBook = '— 全书完 —';

  // commands, as the shortcuts page lists them
  rsCmdOpen = '打开';
  rsCmdCloseBook = '关闭本书';
  rsCmdToggleSidebar = '侧栏';
  rsCmdToggleMode = '切换明暗';
  rsCmdSettings = '设置';
  rsCmdAddBookmark = '加书签';
  rsCmdJump = '跳转';
  rsCmdFind = '查找';
  rsCmdFindNext = '查找下一个';
  rsCmdFindPrev = '查找上一个';
  rsCmdTocRules = '目录规则';
  rsCmdFullScreen = '全屏';
  rsCmdAutoTurn = '自动翻页';
  rsCmdSaveAs = '另存为 UTF-8';
  rsCmdExit = '退出';
  rsCmdSpeak = '朗读';
  rsCmdConvertNone = '不转换';
  rsCmdConvertSimplified = '转为简体';
  rsCmdConvertTraditional = '转为繁体';
  rsCmdAbout = '关于';
  rsCmdCopy = '复制';
  rsCmdSelectAll = '全选';
  rsCmdNextLine = '下一行';
  rsCmdPrevLine = '上一行';
  rsCmdNextPage = '下一页';
  rsCmdPrevPage = '上一页';
  rsCmdNextParagraph = '下一段';
  rsCmdGotoStart = '到开头';
  rsCmdGotoEnd = '到末尾';

  // main window
  rsTitleWithBook = '%s · TyReader';
  rsRecentRow = '%s · %d%% · %s';
  rsRecentFileMissing = '（文件不在了）';
  rsRemoveBookConfirm = '从列表中移除“%s”？它的阅读位置和 %d 个书签都会删除，书的文件不受影响。';
  rsListJoin = '%s、%s';   // a list in a sentence, one item more: the list so far, the item
  // the first %s: the formats the reader opens, joined with rsListJoin ('TXT、UMD、EPUB')
  rsRecentEmpty = '把 %s 文件拖进来，或按 %s 打开';   // then the open command's shortcut
  rsRecentEmptyNoKey = '把 %s 文件拖进来，或点标题栏上的打开按钮';
  rsLibraryCount = '书库里有 %d 本书';
  rsOpenDialogTitle = '打开书籍';
  rsBookFilter = '电子书 (*.txt;*.umd;*.epub)|*.txt;*.umd;*.epub|文本文件 (*.txt)|*.txt|' +
    'UMD 电子书 (*.umd)|*.umd|EPUB 电子书 (*.epub)|*.epub|所有文件 (*.*)|*.*';
  rsOpenFailed = '打不开这本书：%s';   // %s: what went wrong (out of memory on a very large file)
  // %s: the file's name
  rsFileMissing = '文件不存在：%s';
  rsFileUnreadable = '无法读取文件：%s';
  rsFileBadFormat = '文件格式不对或已损坏：%s';
  rsNoBookOpen = '没有打开的书。';
  rsHintWithShortcut = '%s (%s)';   // a button's hint, its command's first shortcut
  rsHintOpen = '打开书籍';
  rsHintSettings = '设置';
  rsHintDarkMode = '切换到深色模式';
  rsHintLightMode = '切换到浅色模式';
  rsSettingsReset = '设置文件已损坏，已另存一份并恢复默认设置。';
  rsSettingsUnreadable = '设置文件读不出来，本次对设置的改动不会保存。';
  rsLibraryReset = '书库文件已损坏，已另存一份并新建书库。';
  rsLibraryUnreadable = '书库文件暂时读不出来，阅读进度先留在内存里，能读时再保存。';
  rsSaveFailed = '保存失败：%s';
  rsLibraryNewer = '书库文件来自更新版本的 TyReader，本次的改动不会保存。';
  rsLibrarySetAside = '书库文件在运行中损坏了，已另存一份，并用本窗口里的书库重写。';
  rsLibrarySaveSkipped = '书库文件暂时写不进去（被占用或读不出），阅读进度先留在内存里，稍后会再试。';
  rsHintSidebar = '侧栏';
  rsTocEmpty = '没有找到章节。右键可以换目录规则。';
  rsTocTruncated = '只列出了前 5000 章';
  rsReadLessThanAMinute = '已读不到 1 分钟';
  rsReadMinutes = '已读 %d 分钟';
  rsReadHours = '已读 %d 小时 %d 分';
  rsBookmarkRow = '%s　%s';
  rsBookmarksEmpty = '还没有书签。按 %s 在当前位置加一个。';   // %s: the add-bookmark shortcut
  rsBookmarksEmptyNoKey = '还没有书签。点标题栏上的书签按钮在当前位置加一个。';
  rsBookmarkAdded = '已加书签';
  rsBookmarkExists = '这里已经有书签了';
  rsRenameBookmarkTitle = '重命名书签';
  rsRenameBookmarkPrompt = '书签名（留空则显示摘要）：';
  rsCopied = '已复制 %d 个字';
  rsNothingSelected = '还没有选中文字：按住左键拖过要复制的文字';
  rsJumpTitle = '跳转';
  rsJumpPrompt = '输入百分比（如 35%）或第几个字（如 120000）：';
  rsJumpInvalid = '没看懂要跳到哪里：请输入 0–100% 或一个字数';
  rsHintAddBookmark = '加书签';
  rsSearchNoHits = '无结果';
  rsSearchBadPattern = '正则写错了：%s';
  rsSearchMoreHits = '还有 %d 处没有列出，用“下一个”继续';
  rsSearchWrapped = '已回到开头继续';
  rsSearchWrappedToEnd = '已回到末尾继续';
  rsHintFind = '查找';
  rsFindBoxHint = '查找';
  rsHintRegex = '正则表达式';
  rsHintFindPrev = '上一个';
  rsHintFindNext = '下一个';
  rsHintCloseFind = '关闭 (Esc)';   // Esc is fixed, not a command: it cannot be changed
  rsTocUpdated = '目录已更新：%d 章';
  rsAutoTurnEnded = '已到全书末尾，自动翻页停了';
  rsHintAutoTurnStart = '开始自动翻页';
  rsHintAutoTurnStop = '停止自动翻页';
  rsHintFullScreen = '全屏';
  rsHintLeaveFullScreen = '退出全屏';
  rsSaveAsTitle = '另存为 UTF-8 文本';
  rsSaveAsFilter = '文本文件 (*.txt)|*.txt|所有文件 (*.*)|*.*';
  rsSavedAs = '已另存为 %s';
  rsSaveReadOnly = '“%s”是只读文件，没有保存。';   // %s: the file's name
  rsHintSpeakStart = '开始朗读';
  rsHintSpeakStop = '停止朗读';
  rsSpeechEnded = '朗读到了书末。';
  rsSpeechFailed = '朗读没有出声，已停止。';
  rsSpeechSample = '这是朗读的试听。';
  rsBossKeyTaken = '老板键 %s 已被别的程序占用，没有生效。';   // %s: the key
  rsBossKeyUsedByCommand = '%s 已经用于“%s”，不能当老板键。';   // the key, the command that has it
  rsAboutDescription = '本地小说阅读器，AwayReader 的新版。';
  rsRestReminder = '已经读了 %d 小时，休息一下眼睛吧。';   // %d: the settings' hours

  // TOC rules dialog
  rsTocPresetAuto = '自动识别';
  rsTocPresetChinese = '中文章节';
  rsTocPresetEnglish = '英文 Chapter';
  rsTocPresetNumber = '纯数字标题';
  rsTocPresetCustom = '自定义';
  rsTocFound = '找到 %d 章';
  rsTocNoMatch = '没有匹配的行。每一行（不超过 40 个字）单独匹配。';

  // settings dialog
  rsDefaultFont = '默认字体';
  rsSchemeTheme = '跟随主题';
  rsSchemePaper = '纸张';
  rsSchemeGreen = '护眼绿';
  rsSchemeNight = '夜间';
  rsSchemeCustom = '自定义';
  rsSchemeSample = '雨是从傍晚开始下的，打在青石板上。';
  rsPictureCenter = '居中';
  rsPictureStretch = '拉伸';
  rsPictureTile = '平铺';
  rsNoPicture = '未选图片';
  rsPictureDialogTitle = '选择背景图片';
  rsScrollBarHidden = '不显示';
  rsScrollBarAuto = '自动隐藏';
  rsScrollBarAlways = '一直显示';
  rsAutoTurnLine = '按行';
  rsAutoTurnPage = '按页';
  rsAutoTurnScroll = '平滑滚动';
  rsScrollSpeed = '%d 像素/秒';
  rsVoiceDefault = '默认';
  rsShortcutTaken = '%s 已经用于“%s”。改给现在这个命令吗？';   // the key, the command that has it
  // one character alone would be a Char constant, which a resourcestring cannot be
  rsShortcutNone = '—' + '';
  rsShortcutSeparator = '、' + '';   // between a command's keys in the list
  // the second sentence: tyreader.commands.ShortcutAllowedFor
  rsShortcutHelp = '在框里按下组合键，再点“添加”。Esc、Enter、Tab、Backspace 不能用作快捷键。' +
    '除翻页、移动、复制和全选外，其他命令的快捷键要带 Ctrl 或 Alt，或用 F1–F24，' +
    '但不能用 Ctrl+C、Ctrl+V 这类编辑键。';

{ The command's name: rsCmdOpen ... rsCmdGotoEnd; the simplified/traditional settings combo
  box's rows are the three conversion commands' names. }
function CommandName(ACommand: TCommand): string;

implementation

function CommandName(ACommand: TCommand): string;
begin
  case ACommand of
    cmOpen: Result := rsCmdOpen;
    cmCloseBook: Result := rsCmdCloseBook;
    cmToggleSidebar: Result := rsCmdToggleSidebar;
    cmToggleMode: Result := rsCmdToggleMode;
    cmSettings: Result := rsCmdSettings;
    cmAddBookmark: Result := rsCmdAddBookmark;
    cmJump: Result := rsCmdJump;
    cmFind: Result := rsCmdFind;
    cmFindNext: Result := rsCmdFindNext;
    cmFindPrev: Result := rsCmdFindPrev;
    cmTocRules: Result := rsCmdTocRules;
    cmFullScreen: Result := rsCmdFullScreen;
    cmAutoTurn: Result := rsCmdAutoTurn;
    cmSaveAs: Result := rsCmdSaveAs;
    cmExit: Result := rsCmdExit;
    cmSpeak: Result := rsCmdSpeak;
    cmConvertNone: Result := rsCmdConvertNone;
    cmConvertSimplified: Result := rsCmdConvertSimplified;
    cmConvertTraditional: Result := rsCmdConvertTraditional;
    cmAbout: Result := rsCmdAbout;
    cmCopy: Result := rsCmdCopy;
    cmSelectAll: Result := rsCmdSelectAll;
    cmNextLine: Result := rsCmdNextLine;
    cmPrevLine: Result := rsCmdPrevLine;
    cmNextPage: Result := rsCmdNextPage;
    cmPrevPage: Result := rsCmdPrevPage;
    cmNextParagraph: Result := rsCmdNextParagraph;
    cmGotoStart: Result := rsCmdGotoStart;
    cmGotoEnd: Result := rsCmdGotoEnd;
  else
    Result := '';
  end;
end;

end.
