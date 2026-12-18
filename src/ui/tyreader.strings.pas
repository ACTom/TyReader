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

  // settings dialog
  rsDefaultFont = '默认字体';

implementation

end.
