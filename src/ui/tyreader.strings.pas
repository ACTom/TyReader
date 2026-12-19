unit tyreader.strings;

{$mode objfpc}{$H+}{$codepage utf8}

interface

resourcestring
  rsAppTitle = 'TyReader';
  rsEndOfBook = '— 全书完 —';

  // main window
  rsTitleWithBook = '%s · TyReader';
  rsRecentRow = '%s · %d%% · %s';
  rsRecentFileMissing = '（文件不在了）';
  rsRemoveBookConfirm = '从列表中移除“%s”？它的阅读位置和 %d 个书签都会删除，书的文件不受影响。';
  rsRecentEmpty = '把 txt 文件拖进来，或按 Ctrl+O 打开';
  rsLibraryCount = '书库里有 %d 本书';
  rsOpenDialogTitle = '打开书籍';
  rsHintOpen = '打开书籍 (Ctrl+O)';
  rsHintSettings = '设置';
  rsHintDarkMode = '切换到深色模式';
  rsHintLightMode = '切换到浅色模式';
  rsSettingsReset = '设置文件已损坏，已另存一份并恢复默认设置。';
  rsSettingsUnreadable = '设置文件读不出来，本次对设置的改动不会保存。';
  rsLibraryReset = '书库文件已损坏，已另存一份并新建书库。';
  rsLibraryUnreadable = '书库文件读不出来，本次的阅读进度不会保存。';
  rsSaveFailed = '保存失败：%s';
  rsLibraryNewer = '书库文件来自更新版本的 TyReader，本次的改动不会保存。';
  rsLibrarySetAside = '书库文件在运行中损坏了，已另存一份，并用本窗口里的书库重写。';
  rsLibrarySaveSkipped = '书库文件暂时写不进去（被占用或读不出），阅读进度先留在内存里，稍后会再试。';
  rsHintSidebar = '侧栏 (Ctrl+T)';
  rsTocEmpty = '没有找到章节。右键可以换目录规则。';
  rsTocTruncated = '只列出了前 5000 章';
  rsReadLessThanAMinute = '已读不到 1 分钟';
  rsReadMinutes = '已读 %d 分钟';
  rsReadHours = '已读 %d 小时 %d 分';
  rsBookmarkRow = '%s　%s';
  rsBookmarksEmpty = '还没有书签。按 Ctrl+B 在当前位置加一个。';
  rsBookmarkAdded = '已加书签';
  rsBookmarkExists = '这里已经有书签了';
  rsRenameBookmarkTitle = '重命名书签';
  rsRenameBookmarkPrompt = '书签名（留空则显示摘要）：';
  rsJumpTitle = '跳转';
  rsJumpPrompt = '输入百分比（如 35%）或第几个字（如 120000）：';
  rsJumpInvalid = '没看懂要跳到哪里：请输入 0–100% 或一个字数';
  rsHintAddBookmark = '加书签 (Ctrl+B)';
  rsSearchNoHits = '无结果';
  rsSearchBadPattern = '正则写错了：%s';
  rsSearchMoreHits = '还有 %d 处没有列出，用“下一个”继续';
  rsSearchWrapped = '已回到开头继续';
  rsSearchWrappedToEnd = '已回到末尾继续';
  rsHintFind = '查找 (Ctrl+F)';
  rsFindBoxHint = '查找';
  rsHintRegex = '正则表达式';
  rsHintFindPrev = '上一个 (Shift+F3)';
  rsHintFindNext = '下一个 (F3)';
  rsHintCloseFind = '关闭 (Esc)';
  rsTocUpdated = '目录已更新：%d 章';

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

implementation

end.
