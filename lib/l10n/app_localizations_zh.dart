// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'A B S O R B';

  @override
  String get online => '在线';

  @override
  String get offline => '离线';

  @override
  String get stillOffline => '仍处于离线状态。点击重试。';

  @override
  String get retry => '重试';

  @override
  String get listsNone => '暂无收藏集或播放列表';

  @override
  String get listsNoneHint => '收藏集和播放列表是在您的 Audiobookshelf 服务器上创建的，并会显示在这里。';

  @override
  String get listsLoadFailed => '无法加载您的列表';

  @override
  String get listsLoadFailedHint => 'Absorb 无法连接到您的服务器以获取收藏集和播放列表。';

  @override
  String get listsNoneBookOrbit => '没有收藏夹或智能范围';

  @override
  String get listsNoneHintBookOrbit => '收藏夹和智能范围在你的 BookOrbit 服务器上创建，并会显示在这里。';

  @override
  String get listsLoadFailedHintBookOrbit => 'Absorb 无法连接到你的服务器以获取收藏夹和智能范围。';

  @override
  String get cancel => '取消';

  @override
  String get delete => '删除';

  @override
  String get remove => '移除';

  @override
  String get save => '保存';

  @override
  String get done => '完成';

  @override
  String get edit => '编辑';

  @override
  String get search => '搜索';

  @override
  String get chapterIndex => '选集';

  @override
  String get apply => '应用';

  @override
  String get enable => '启用';

  @override
  String get clear => '清除';

  @override
  String get off => '关闭';

  @override
  String get disabled => '已禁用';

  @override
  String get later => '稍后';

  @override
  String get whatsNewTitle => 'Absorb 已更新';

  @override
  String whatsNewContent(String version) {
    return '你当前使用的是 $version。';
  }

  @override
  String get whatsNewSeeFull => '查看完整更新日志';

  @override
  String get showWhatsNewOnLaunch => '显示更新说明';

  @override
  String get showWhatsNewOnLaunchOnSubtitle => '开启 - 更新后首次启动时展示本次更新要点';

  @override
  String get showWhatsNewOnLaunchOffSubtitle => '关闭 - 不再显示更新说明';

  @override
  String get whatsNewButton => '查看更新内容';

  @override
  String get whatsNewKeepShowing => '每次更新后都显示';

  @override
  String get whatsNewKeepShowingHint => '之后可在设置中重新开启';

  @override
  String get settingsWhatsNew => '更新后显示新版说明';

  @override
  String get settingsWhatsNewSubtitle => 'Absorb 更新后弹窗，内含更新日志链接';

  @override
  String get gotIt => '知道了';

  @override
  String get betaLoggingTitle => '日志已开启';

  @override
  String get betaLoggingContent =>
      '这是测试版，Absorb 现在会记录日志以便排查问题。除非你主动分享，日志只保存在这台设备上。\n\n你可以在设置的“问题与支持”中发送它们或将其关闭。若选择关闭，之后的测试版也会保持关闭。';

  @override
  String get preview => '预览';

  @override
  String get or => '或';

  @override
  String get file => '文件';

  @override
  String get more => '更多';

  @override
  String get unknown => '未知';

  @override
  String get untitled => '无标题';

  @override
  String get noThanks => '不了，谢谢';

  @override
  String get stay => '保留';

  @override
  String get homeTitle => '首页';

  @override
  String get continueListening => '继续收听';

  @override
  String get continueReading => '继续阅读';

  @override
  String get continueSeries => '继续收听系列';

  @override
  String get recentlyAdded => '最近添加';

  @override
  String get listenAgain => '重新收听';

  @override
  String get discover => '发现';

  @override
  String get newEpisodes => '最新单集';

  @override
  String get downloads => '下载';

  @override
  String get noDownloadedBooks => '暂无已下载书籍';

  @override
  String get yourLibraryIsEmpty => '您的媒体库空空如也';

  @override
  String get downloadBooksWhileOnline => '在线时下载书籍以离线收听';

  @override
  String get customizeHome => '自定义首页';

  @override
  String get dragToReorderTapEye => '拖动排序，点击眼睛图标显示/隐藏';

  @override
  String get loginTagline => '开始收听之旅';

  @override
  String get loginConnectToServer => '连接到您的服务器';

  @override
  String get loginServerAddress => '服务器地址';

  @override
  String get loginServerHint => 'my.server.com';

  @override
  String get loginServerHelper =>
      'IP 默认端口 13378；自定义端口请直接在地址后加 :端口（如 192.168.1.5:3000）';

  @override
  String get loginCouldNotReachServer => '无法连接到服务器';

  @override
  String get pingFailureTimeout => '连接超时（15 秒）。服务器响应过慢，或中间有网络设备中断了连接。';

  @override
  String get pingFailureDns => '无法解析域名（DNS）。请检查地址是否拼写正确。';

  @override
  String get pingFailureTls =>
      '安全连接（TLS）失败。如果你的服务器使用自签名证书，请打开上方的“信任所有证书”。否则可能是服务器拦截了非浏览器应用。';

  @override
  String get pingFailureRefused => '连接被拒绝——该地址或端口上没有服务在监听。';

  @override
  String get pingFailureEarlyClose => '服务器提前关闭了连接。当代理只支持 HTTP/2 时可能出现这种情况。';

  @override
  String get pingFailureReset => '连接被重置，通常是因为代理或防火墙拦截了该应用，即使浏览器能正常访问。';

  @override
  String pingFailureHttpStatus(int status) {
    return '服务器返回 HTTP $status（而非 200）。';
  }

  @override
  String get pingFailureNotBookOrbit => '服务器有响应，但看起来不是 BookOrbit 服务器。';

  @override
  String get pingFailurePasswordLoginOff => '该 BookOrbit 服务器已关闭密码登录。';

  @override
  String get loginAdvanced => '高级';

  @override
  String get loginCustomHttpHeaders => '自定义 HTTP 请求头';

  @override
  String get loginCustomHeadersDescription =>
      '用于需要额外请求头的 Cloudflare 隧道或反向代理。请在输入服务器 URL 之前添加请求头。';

  @override
  String get loginHeaderName => '请求头名称';

  @override
  String get loginHeaderValue => '值';

  @override
  String get loginAddHeader => '添加请求头';

  @override
  String get loginSelfSignedCertificates => '自签名证书';

  @override
  String get loginTrustAllCertificates => '信任所有证书（用于自签名/自定义 CA 配置）';

  @override
  String get loginApiKey => 'API 密钥';

  @override
  String get loginApiKeyDescription =>
      '使用管理员生成的 API 密钥代替用户名/密码。当账号的令牌刷新失败时很有用。';

  @override
  String get loginWaitingForSso => '正在等待单点登录(SSO)...';

  @override
  String get loginRedirectUri => '重定向 URI: absorb://oauth';

  @override
  String get loginOrSignInManually => '或手动登录';

  @override
  String get loginUsername => '用户名';

  @override
  String get loginUsernameRequired => '请输入用户名';

  @override
  String get loginPassword => '密码';

  @override
  String get loginSignIn => '登录';

  @override
  String loginSignInAs(String username) {
    return '以 $username 登录？';
  }

  @override
  String get loginSignInToServer => '登录到此服务器？';

  @override
  String loginSignedInAs(String username) {
    return '已登录为 $username';
  }

  @override
  String get adminCreateSetupFile => '共享登录';

  @override
  String adminSetupFileDescription(String username) {
    return '为 $username 创建私密登录链接，只能用于 Absorb。';
  }

  @override
  String get adminSetupFileServerUrl => '新用户将使用的服务器 URL';

  @override
  String get adminSetupFileNoteWithHeaders =>
      '将包含专用 API 密钥和您的自定义请求头，以便他们能够连接服务器。请将此链接视同密码。';

  @override
  String get adminSetupFileNote => '将包含一个专用 API 密钥。请将此链接视同密码。';

  @override
  String get adminSetupFileCreate => '创建链接';

  @override
  String get adminSetupFileSaveTitle => '保存设置文件';

  @override
  String get adminSetupFileKeyError => '无法为此用户创建 API 密钥';

  @override
  String adminSetupFileSaved(String username) {
    return '已为 $username 保存设置文件';
  }

  @override
  String adminSetupFileFailed(String error) {
    return '创建登录失败: $error';
  }

  @override
  String get setupLinkShareTitle => '共享登录';

  @override
  String setupLinkShareDescription(String username) {
    return '将这条私密链接发送给他们，或让他们扫描二维码，即可$username 身份登录。';
  }

  @override
  String setupLinkPrivateWarning(String username) {
    return '任何拥有此链接的人都可以以 $username 身份登录。请将其视同密码。';
  }

  @override
  String get setupLinkShare => '共享链接';

  @override
  String get setupLinkCopy => '复制链接';

  @override
  String get setupLinkCopied => '登录链接已复制';

  @override
  String get setupLinkSaveFile => '保存设置文件';

  @override
  String get setupLinkQrError => '此设置链接太大，无法生成二维码。请改为分享链接。';

  @override
  String setupLinkShareSubject(String username) {
    return '$username 的 Absorb 登录';
  }

  @override
  String get setupLinkConfirmTitle => '使用此链接登录？';

  @override
  String setupLinkConfirmBody(String server, String username) {
    return '以 $username 身份登录到 $server？仅在您信任链接的发送者时继续。';
  }

  @override
  String get setupLinkInvalid => '此登录链接无效或不完整';

  @override
  String get setupLinkSigningIn => '正在检查登录链接...';

  @override
  String get loginPlayDownloads => '播放已下载内容';

  @override
  String signedOutDownloadsNote(String username) {
    return '你已退出登录。在这里收听的内容，会在重新用 $username 登录后同步过去。';
  }

  @override
  String get loginPasteLink => '粘贴登录链接';

  @override
  String get loginPasteLinkHelp => '粘贴您收到的完整登录链接。请将其视同密码。';

  @override
  String get loginFailed => '登录失败';

  @override
  String get loginSsoFailed => '单点登录失败或已取消';

  @override
  String get loginSsoAuthFailed => '单点登录认证失败，请重试。';

  @override
  String get loginRestoreFromBackup => '从备份恢复';

  @override
  String get loginInvalidBackupFile => '无效的备份文件';

  @override
  String get loginRestoreBackupTitle => '恢复备份？';

  @override
  String loginRestoreBackupWithAccounts(int count) {
    return '这将恢复所有设置和 $count 个已保存的账户。你将自动登录。';
  }

  @override
  String get loginRestoreBackupNoAccounts => '这将恢复所有设置。此备份中不包含任何账户。';

  @override
  String get loginRestore => '恢复';

  @override
  String loginRestoredAndSignedIn(String username) {
    return '已恢复设置并以 $username 身份登录';
  }

  @override
  String get loginSessionExpired => '设置已恢复。会话已过期 - 请登录以继续。';

  @override
  String get loginSettingsRestored => '设置已恢复';

  @override
  String loginRestoreFailed(String error) {
    return '恢复失败: $error';
  }

  @override
  String get loginSavedAccounts => '已保存账户';

  @override
  String get libraryTitle => '媒体库';

  @override
  String get librarySearchBooksHint => '搜索书籍、系列、作者、旁白...';

  @override
  String get librarySearchShowsHint => '搜索播客和单集...';

  @override
  String get libraryTabLibrary => '媒体库';

  @override
  String get libraryTabSeries => '系列';

  @override
  String get libraryTabAuthors => '作者';

  @override
  String get libraryTabNarrators => '旁白';

  @override
  String get libraryNoBooks => '未找到书籍';

  @override
  String get libraryNoUnfinishedBooks => '没有未读完的书籍';

  @override
  String get libraryNoBooksInProgress => '暂无进行中的书籍';

  @override
  String get libraryNoFinishedBooks => '暂无已完成书籍';

  @override
  String get libraryAllBooksStarted => '所有书籍均已开始';

  @override
  String get libraryNoDownloadedBooks => '暂无已下载书籍';

  @override
  String get libraryNoSeriesFound => '未找到系列';

  @override
  String get libraryNoBooksWithEbooks => '暂无包含电子书的书籍';

  @override
  String get libraryNoBooksMissingMetadata => '没有缺少该元数据的书籍';

  @override
  String get libraryNoItemsMatchingFilter => '没有符合此筛选条件的项目';

  @override
  String libraryNoBooksInGenre(String genre) {
    return '\"$genre\" 中没有找到书籍';
  }

  @override
  String libraryNoBooksWithTag(String tag) {
    return '没有标记为「$tag」的书籍';
  }

  @override
  String get libraryClearFilter => '清除筛选';

  @override
  String get libraryNoAuthorsFound => '未找到作者';

  @override
  String get libraryNoNarratorsFound => '未找到旁白';

  @override
  String get libraryNoResults => '未找到结果';

  @override
  String get librarySearchBooks => '书籍';

  @override
  String get librarySearchItemRemoved => '这本书在服务器上已不存在，已从搜索结果中移除。下拉刷新书库即可重新同步。';

  @override
  String get librarySearchShows => '播客';

  @override
  String get librarySearchEpisodes => '单集';

  @override
  String get librarySearchSeries => '系列';

  @override
  String get librarySearchAuthors => '作者';

  @override
  String get librarySearchTags => '标签';

  @override
  String get librarySearchGenres => '分类';

  @override
  String librarySeriesCount(int count) {
    return '$count 个系列';
  }

  @override
  String libraryAuthorsCount(int count) {
    return '$count 位作者';
  }

  @override
  String libraryNarratorsCount(int count) {
    return '$count 位旁白';
  }

  @override
  String libraryBooksCount(int loaded, int total) {
    return '已加载 $loaded/$total 本书';
  }

  @override
  String libraryListsCount(int collections, int playlists) {
    return '$collections 个书单，$playlists 个播放列表';
  }

  @override
  String get sort => '排序';

  @override
  String get filter => '筛选';

  @override
  String get libraryViewGrid => '网格';

  @override
  String get libraryViewList => '列表';

  @override
  String get filterActive => '筛选 ●';

  @override
  String get name => '名称';

  @override
  String get title => '标题';

  @override
  String get author => '作者';

  @override
  String get dateAdded => '添加日期';

  @override
  String get numberOfBooks => '书籍数量';

  @override
  String get sortTotalDuration => '总时长';

  @override
  String get sortLastBookAdded => '最近添加';

  @override
  String get sortLastBookUpdated => '最近更新';

  @override
  String get publishedYear => '出版年份';

  @override
  String get duration => '时长';

  @override
  String get random => '随机';

  @override
  String get collapseSeries => '折叠系列';

  @override
  String get notFinished => '未完成';

  @override
  String get inProgress => '正在收听';

  @override
  String get filterFinished => '已听完';

  @override
  String get notStarted => '未开始';

  @override
  String get serialFollowing => '追更';

  @override
  String get serialFollow => '追更';

  @override
  String get serialUnfollow => '取消追更';

  @override
  String get serialFollowedToast => '已加入追更';

  @override
  String get serialUnfollowedToast => '已取消追更';

  @override
  String get serialBadgeFollowing => '连载中';

  @override
  String get serialCaughtUpLabel => '已追到最新';

  @override
  String get serialCaughtUpToast => '已追到最新，等待更新';

  @override
  String get serialFollowFinishedClearedToast => '已加入追更，已完成状态已取消';

  @override
  String get serialFinishedDisabledToast => '连载中的书籍不能标记为已完成，请先取消追更';

  @override
  String get serialCaughtUpActionTitle => '追完后再点播放';

  @override
  String get serialCaughtUpReplayLast => '从最后一章开头重播';

  @override
  String get serialCaughtUpShowHint => '显示等待更新提示';

  @override
  String get serialAutoRemoveFinishedTitle => '播完后自动从正在收听移除';

  @override
  String get serialAutoRemoveFinishedOnSubtitle => '开启 - 听完的书会自动从正在收听移除';

  @override
  String get serialAutoRemoveFinishedOffSubtitle => '关闭 - 听完的书仍留在正在收听，直到手动移除';

  @override
  String get serialUpdateNoticeEveryStartTitle => '冷启动时重复显示新章节提示';

  @override
  String get serialUpdateNoticeEveryStartOnSubtitle =>
      '开启 - 每次冷启动都会再次显示未读的新增章节数';

  @override
  String get serialUpdateNoticeEveryStartOffSubtitle =>
      '关闭 - 每次新增章节只显示一次，后续冷启动不再显示';

  @override
  String get serialSettingsTitle => '追更设置';

  @override
  String get serialSettingsSubtitle => '更新后的续播位置、收尾与提示行为';

  @override
  String get serialFollowModeTitle => '追更方式';

  @override
  String get serialFollowModeAuto => '自动追更';

  @override
  String get serialFollowModeManual => '手动追更';

  @override
  String get serialResumePositionTitle => '更新后续播位置';

  @override
  String get serialResumeFirstNewChapter => '新章第一章';

  @override
  String get serialResumeLastOldChapter => '旧章最后一章';

  @override
  String serialNewChapters(int count) {
    return '更新 $count 章';
  }

  @override
  String get serialHasUpdate => '有更新';

  @override
  String get serialUpdateContinue => '有新章可听';

  @override
  String get libraryNoFollowingBooks => '还没有追更的书';

  @override
  String get downloaded => '已下载';

  @override
  String get hasEbook => '含电子书';

  @override
  String get noEbook => '无电子书';

  @override
  String get hasSupplementaryEbook => '有补充电子书';

  @override
  String get noSupplementaryEbook => '无补充电子书';

  @override
  String get noSeries => '无系列';

  @override
  String get publishedDecade => '出版年代';

  @override
  String get tracks => '音轨';

  @override
  String get noTracks => '无音轨';

  @override
  String get singleTrack => '单音轨';

  @override
  String get multipleTracks => '多音轨';

  @override
  String get abridged => '删节版';

  @override
  String get issues => '问题';

  @override
  String get rssFeedOpen => 'RSS 订阅源已打开';

  @override
  String get explicitContent => '敏感内容';

  @override
  String get missingMetadata => '缺失元数据';

  @override
  String get genre => '分类';

  @override
  String get tag => '标签';

  @override
  String get clearFilter => '清除筛选';

  @override
  String get noGenresFound => '未找到分类';

  @override
  String get noTagsFound => '未找到标签';

  @override
  String get asc => '升序';

  @override
  String get desc => '降序';

  @override
  String get sortFileSize => '文件大小';

  @override
  String get lastUpdated => '最后更新';

  @override
  String get fileCreated => '文件创建时间';

  @override
  String get lastModified => '最后修改时间';

  @override
  String get authorFirstLast => '作者（名 姓）';

  @override
  String get authorLastFirst => '作者（姓, 名）';

  @override
  String get progressSort => '进度';

  @override
  String get dateStarted => '开始日期';

  @override
  String get dateFinished => '完成日期';

  @override
  String get episodeCount => '集数';

  @override
  String get sequence => '系列序号';

  @override
  String get absorbingTitle => '正在收听';

  @override
  String get absorbingStop => '停止';

  @override
  String get absorbingManageQueue => '收听列表';

  @override
  String get absorbingPanelPin => '固定在播放器旁';

  @override
  String get absorbingPanelUnpin => '悬浮在播放器上方';

  @override
  String get miniPlayer => '迷你播放器';

  @override
  String get fullScreenWindow => '全屏';

  @override
  String get fullScreenLeave => '退出全屏';

  @override
  String get miniPlayerBack => '返回 Absorb';

  @override
  String get desktopAbsorbingQueueHint => '在书籍或单集上使用「添加到收听中」即可加入这里，按此顺序播放。';

  @override
  String get desktopUnknownAuthor => '未知作者';

  @override
  String get desktopMute => '静音';

  @override
  String get desktopUnmute => '取消静音';

  @override
  String desktopVolumePercent(int percent) {
    return '音量 $percent%';
  }

  @override
  String get desktopReplaceCovers => '替换封面';

  @override
  String get desktopReplaceDetails => '替换详情';

  @override
  String get workspaceAccount => '账号';

  @override
  String get workspaceDeselect => '取消选择';

  @override
  String get workspaceSmallerCovers => '缩小封面';

  @override
  String get workspaceBiggerCovers => '放大封面';

  @override
  String get workspaceKeepSidebarOpen => '保持侧栏展开';

  @override
  String get workspaceUnpinSidebar => '取消固定侧栏';

  @override
  String get workspaceSmartScope => '智能范围';

  @override
  String get absorbingDone => '完成';

  @override
  String get absorbingNoDownloadedEpisodes => '暂无已下载剧集';

  @override
  String get absorbingNoDownloadedBooks => '暂无已下载书籍';

  @override
  String get absorbingNothingPlayingYet => '暂无正在播放的内容';

  @override
  String get absorbingNothingAbsorbingYet => '暂无收听中的内容';

  @override
  String get absorbingDownloadEpisodesToListen => '下载单集以离线收听';

  @override
  String get absorbingDownloadBooksToListen => '下载书籍以离线收听';

  @override
  String get absorbingStartEpisodeFromShows => '从播客标签页开始播放剧集';

  @override
  String get absorbingStartBookFromLibrary => '从媒体库标签页开始播放书籍';

  @override
  String get carModeTitle => '车载模式';

  @override
  String get carModeNoBookLoaded => '未加载书籍';

  @override
  String get carModeBookLabel => '书籍';

  @override
  String get carModeChapterLabel => '章节';

  @override
  String get carModeBookmarkDefault => '书签';

  @override
  String get carModeBookmarkAdded => '已添加书签';

  @override
  String get downloadsTitle => '下载';

  @override
  String get downloadsCancelSelection => '取消选择';

  @override
  String get downloadsSelect => '选择';

  @override
  String get downloadsNoDownloads => '暂无下载';

  @override
  String get downloadsDownloading => '下载中';

  @override
  String get downloadsQueued => '排队中';

  @override
  String get downloadsCompleted => '已完成';

  @override
  String get downloadsEbooks => '电子书';

  @override
  String get downloadsWaiting => '等待中...';

  @override
  String get downloadsCancel => '取消';

  @override
  String get downloadsDelete => '删除';

  @override
  String downloadsDeleteCount(int count) {
    return '删除 $count 个下载项？';
  }

  @override
  String get downloadsFreeUpSpace => '释放空间';

  @override
  String get downloadsPickFinished => '已听完';

  @override
  String get downloadsPickUnopened => '超过一个月未打开';

  @override
  String get downloadsPickLarge => '超过 500 MB';

  @override
  String get downloadsDeleteContent => '已下载的文件将从本设备中移除。';

  @override
  String downloadsDeletedCount(int count) {
    return '已删除 $count 个下载项';
  }

  @override
  String get downloadsRemoveTitle => '移除下载？';

  @override
  String downloadsRemoveContent(String title) {
    return '从本设备中删除 \"$title\"？';
  }

  @override
  String get downloadsRemoveEbookClause => '包含已下载的电子书。';

  @override
  String get downloadsRemoveEbookTitle => '删除电子书？';

  @override
  String get downloadsRemoveEbookBody => '从本设备中删除已下载的电子书？音频文件会保留。';

  @override
  String get downloadsSwipeHint => '左滑可删除';

  @override
  String downloadsRemovedTitle(String title) {
    return '\"$title\" 已移除';
  }

  @override
  String downloadFailedMissingFile(String title) {
    return '无法下载 \"$title\" - 它的某个文件不在服务器上，扫描书架可能可以修复。';
  }

  @override
  String downloadFailedNoSpace(String title) {
    return '无法下载 \"$title\" - 存储空间不足';
  }

  @override
  String downloadFailedPermission(String title) {
    return '无法下载 \"$title\" - 请检查设置中的下载位置';
  }

  @override
  String downloadFailedGeneric(String title) {
    return '无法下载 \"$title\"';
  }

  @override
  String downloadsSelectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String get bookmarksTitle => '全部书签';

  @override
  String get bookmarksTabBookmarks => '书签';

  @override
  String get bookmarksTabHighlights => '划线';

  @override
  String get highlightOpenInBook => '在书中打开';

  @override
  String get bookmarksTabWords => '单词';

  @override
  String get wordsEmpty => '阅读时查询的单词会保存在这里。';

  @override
  String wordsReviewDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '复习 $count 个单词',
      one: '复习 1 个单词',
    );
    return '$_temp0';
  }

  @override
  String get wordsReviewTitle => '复习单词';

  @override
  String wordsReviewLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还剩 $count 个单词',
      one: '还剩 1 个单词',
    );
    return '$_temp0';
  }

  @override
  String get wordsReviewDone => '全部完成';

  @override
  String get wordsShowMeaning => '显示释义';

  @override
  String get wordsForgot => '忘记了';

  @override
  String get wordsGotIt => '记住了';

  @override
  String get wordsSave => '收藏单词';

  @override
  String get wordsRemoveFromSaved => '从收藏的单词中移除';

  @override
  String wordsRemoved(String word) {
    return '已移除「$word」';
  }

  @override
  String get highlightDeleteAction => '删除划线';

  @override
  String get highlightDeleted => '划线已删除';

  @override
  String highlightsDeleteCount(int count) {
    return '删除 $count 条划线？';
  }

  @override
  String highlightsDeletedCount(int count) {
    return '已删除 $count 条划线';
  }

  @override
  String get quoteShareTitle => '分享引用';

  @override
  String get quoteShareAction => '分享';

  @override
  String get quoteShareFailed => '无法生成引用图片';

  @override
  String get quoteShapePortrait => '竖版';

  @override
  String get quoteShapeSquare => '方形';

  @override
  String get quoteShapeStory => '故事';

  @override
  String get quoteStyleBlur => '模糊';

  @override
  String get quoteStyleDim => '变暗';

  @override
  String get quoteStyleNone => '纯封面';

  @override
  String get quoteTextLight => '浅色文字';

  @override
  String get quoteTextDark => '深色文字';

  @override
  String get quoteFieldTitle => '标题';

  @override
  String get quoteFieldDetail => '详情';

  @override
  String get quoteFieldDetailHint => '作者、章节、页码、谁说的';

  @override
  String highlightsMeta(String chapter, String date) {
    return '$chapter · $date';
  }

  @override
  String get bookmarksCancelSelection => '取消选择';

  @override
  String get bookmarksSortedByNewest => '按最新排序';

  @override
  String get bookmarksSortedByPosition => '按位置排序';

  @override
  String get bookmarksSelect => '选择';

  @override
  String get bookmarksNoBookmarks => '暂无书签';

  @override
  String get bookmarksSearchHint => '搜索书签';

  @override
  String get bookmarksNoMatches => '没有匹配的书签';

  @override
  String batchDownloadQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在下载 $count 本书',
      one: '正在下载 1 本书',
    );
    return '$_temp0';
  }

  @override
  String get batchDownloadNothingNew => '已下载过了';

  @override
  String bookmarksDeleteCount(int count) {
    return '删除 $count 个书签？';
  }

  @override
  String get bookmarksDeleteContent => '此操作无法撤销。';

  @override
  String bookmarksDeletedCount(int count) {
    return '已删除 $count 个书签';
  }

  @override
  String get bookmarksJumpTitle => '跳转到书签？';

  @override
  String bookmarksJumpContent(String title, String position, String bookTitle) {
    return '\"$title\" 位于 $position\n在《$bookTitle》中';
  }

  @override
  String get bookmarksJump => '跳转';

  @override
  String get bookmarksNotConnected => '未连接到服务器';

  @override
  String get bookmarksCouldNotLoad => '无法加载书籍';

  @override
  String bookmarksSelectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String get statsTitle => '你的统计';

  @override
  String get statsCouldNotLoad => '无法加载统计数据';

  @override
  String get statsTotalListeningTime => '总收听时长';

  @override
  String get statsHoursUnit => '小时';

  @override
  String get statsMinutesUnit => '分钟';

  @override
  String get statsSecondsUnit => '秒';

  @override
  String statsDaysOfAudio(String days) {
    return '相当于 $days 天的音频';
  }

  @override
  String statsHoursOfAudio(String hours) {
    return '相当于 $hours 小时的音频';
  }

  @override
  String get statsToday => '今日';

  @override
  String get statsThisWeek => '本周';

  @override
  String get statsThisMonth => '本月';

  @override
  String get statsActivity => '活动';

  @override
  String get statsCurrentStreak => '当前连续天数';

  @override
  String get statsBestStreak => '最佳连续天数';

  @override
  String get statsFinished => '已完成';

  @override
  String get statsBooksFinished => '书籍';

  @override
  String get statsEpisodesFinished => '单集';

  @override
  String get statsBooksThisYear => '今年书籍';

  @override
  String get statsEpisodesThisYear => '今年单集';

  @override
  String get statsRemoveFromYearTitle => '从今年中移除';

  @override
  String statsRemoveFromYearWithDate(String date, String title) {
    return '服务器上的完成日期仍将为 $date。这只会将「$title」从您的 Absorb 今年书籍列表中移除。';
  }

  @override
  String statsRemoveFromYearNoDate(String title) {
    return '完成日期仍保留在服务器上。这只会将「$title」从您的 Absorb 今年书籍列表中移除。';
  }

  @override
  String get statsRemovedFromYear => '已从今年中移除';

  @override
  String get statsAddBackToYearTitle => '加回今年';

  @override
  String statsAddBackToYearBody(String title) {
    return '将「$title」加回您的 Absorb 今年书籍列表？';
  }

  @override
  String get statsAddBack => '加回';

  @override
  String get statsAddedBackToYear => '已加回今年';

  @override
  String get statsHiddenFromYear => '已从今年隐藏';

  @override
  String get statsNothingHidden => '没有隐藏的内容';

  @override
  String get settingsCustomizeStats => '自定义统计';

  @override
  String get statsGoalTitle => '收听目标';

  @override
  String get statsGoalOff => '关闭';

  @override
  String get statsGoalDaily => '每日';

  @override
  String get statsGoalWeekly => '每周';

  @override
  String get statsGoalMonthly => '每月';

  @override
  String get statsGoalTarget => '目标';

  @override
  String get statsGoalEnterTitle => '设置目标';

  @override
  String get statsGoalEnterTimeHint => '分钟或 h:mm';

  @override
  String statsBooksShort(int count) {
    return '$count 本书';
  }

  @override
  String get statsBookChallengeTitle => '阅读挑战';

  @override
  String get statsBookChallengeDesc => '今年要读完的书籍';

  @override
  String get statsDailyGoal => '每日目标';

  @override
  String get statsWeeklyGoal => '每周目标';

  @override
  String get statsMonthlyGoal => '每月目标';

  @override
  String statsGoalProgress(String done, String target) {
    return '$done / $target';
  }

  @override
  String statsBookChallengeProgress(int done, int target) {
    return '已完成 $done/$target 本书';
  }

  @override
  String get statsGoalReached => '已达成目标';

  @override
  String get statsGoalPaceTickHint => '色块＝完成进度，竖线＝周期时间已过';

  @override
  String get statsChartTitle => '收听图表';

  @override
  String get statsChartBar => '柱状图';

  @override
  String get statsChartLine => '折线图';

  @override
  String get statsChartHeatmap => '热力图';

  @override
  String get statsChartDays7 => '7 天';

  @override
  String get statsChartDays30 => '30天';

  @override
  String get statsLast30Days => '过去 30 天';

  @override
  String get statsThisYearTitle => '今年';

  @override
  String get statsSectionsTitle => '分区';

  @override
  String get statsSectionTimePeriods => '时间段';

  @override
  String get statsHeatmapLess => '更少';

  @override
  String get statsHeatmapMore => '更多';

  @override
  String get statsDayOfWeek => '每周日均';

  @override
  String get statsTimeSavedLabel => '倍速节省的时间';

  @override
  String statsTimeSavedSince(String date) {
    return '自 $date 起';
  }

  @override
  String get statsTimeSavedReset => '重置节省的时间';

  @override
  String get statsTimeSavedResetConfirm => '节省的时间将从今天开始重新计时。';

  @override
  String get statsTimeSavedResetDone => '节省的时间已重置';

  @override
  String statsOnPaceFor(int count) {
    return '按当前进度，今年可读完 $count 本书';
  }

  @override
  String get statsDaysActive => '活跃天数';

  @override
  String get statsDailyAverage => '日均时长';

  @override
  String get statsLast7Days => '过去7天';

  @override
  String get statsMostListened => '收听最多';

  @override
  String get statsRecentSessions => '最近会话';

  @override
  String get appShellHomeTab => '首页';

  @override
  String get appShellLibraryTab => '媒体库';

  @override
  String get appShellAbsorbingTab => '正在收听';

  @override
  String get appShellStatsTab => '统计';

  @override
  String get appShellSettingsTab => '设置';

  @override
  String get appShellDiscoverTab => '发现';

  @override
  String get appShellShowsTab => '节目';

  @override
  String get appShellPodcastsTab => '播客';

  @override
  String get libraryTabEpisodes => '单集';

  @override
  String get filterAllEpisodes => '全部';

  @override
  String get filterUnplayed => '未播放';

  @override
  String get episodeFeedEmpty => '没有符合此筛选条件的单集';

  @override
  String get podcastFilterUpNext => '接下来';

  @override
  String get podcastFilterNew => '最新';

  @override
  String get settingsPodcastTab => '播客标签页';

  @override
  String get settingsPodcastTabDesc => '在底部栏中为某个播客媒体库单独增加一个标签页';

  @override
  String get settingsPodcastTabLibrary => '播客标签页媒体库';

  @override
  String get settingsStatsTab => '统计标签页';

  @override
  String get settingsStatsTabDesc => '在底部栏保留统计入口；关闭后可为小屏幕腾出更多空间';

  @override
  String get settingsOpenStats => '打开统计';

  @override
  String get settingsMergeImpliedByPodcastTab => '启用播客标签页时始终开启';

  @override
  String get settingsEpisodeNotifs => '通知设置';

  @override
  String get settingsEpisodeNotifsDesc => '在后台检查新的播客单集和即将上架的书籍';

  @override
  String get notifIntervalOff => '关闭';

  @override
  String notifIntervalMinutes(int n) {
    return '每 $n 分钟';
  }

  @override
  String get notifIntervalHour => '每小时';

  @override
  String notifIntervalHours(int n) {
    return '每 $n 小时';
  }

  @override
  String get settingsBatteryUnrestricted => '允许不受限制地使用电池';

  @override
  String get settingsBatteryUnrestrictedDesc => '防止系统在某些手机上暂停后台检查';

  @override
  String get appShellPressBackToExit => '再按一次返回键退出';

  @override
  String get settingsTitle => '设置';

  @override
  String get sectionAppearance => '外观';

  @override
  String get languageLabel => '语言';

  @override
  String get languageSystemDefault => '跟随系统';

  @override
  String get languageHelpTranslateInvite => '想帮 Absorb 翻译成你的语言吗？';

  @override
  String get themeLabel => '主题';

  @override
  String get themeDark => '深色';

  @override
  String get themeOled => 'OLED';

  @override
  String get themeLight => '浅色';

  @override
  String get themeAuto => '自动';

  @override
  String get colorSourceLabel => '颜色来源';

  @override
  String get colorSourceCoverDescription => '应用颜色跟随当前播放书籍的封面';

  @override
  String get colorSourceWallpaperDescription => '应用颜色跟随系统壁纸';

  @override
  String get colorSourceWallpaper => '壁纸';

  @override
  String get colorSourceNowPlaying => '正在播放';

  @override
  String get colorSourceDynamic => '动态';

  @override
  String get colorSourceManual => '手动';

  @override
  String get colorSourceManualDescription => '使用您在下方选择的固定应用颜色';

  @override
  String get colorSourceCustom => '自定义';

  @override
  String get useColorEverywhereLabel => '在所有地方使用此颜色';

  @override
  String get useColorEverywhereSubtitle =>
      '同时使用您设置的颜色为书籍详情页和播放器卡片着色，而不是使用每本书的封面颜色';

  @override
  String get flatBackgroundLabel => '纯色背景';

  @override
  String get flatBackgroundSubtitle => '页面背后不再有辉光。深色模式下 OLED 屏幕为纯黑色。';

  @override
  String get appStyleLabel => '应用页面';

  @override
  String get appStyleGlow => '光晕';

  @override
  String get appStyleTonal => '色调';

  @override
  String get appStyleFlat => '纯平';

  @override
  String get appStyleGlowDescription => '灰色页面，顶部带柔和色彩光晕';

  @override
  String get appStyleTonalDescription => '页面、栏和弹窗都采用主题色';

  @override
  String get tonalStrengthLabel => '色调强度';

  @override
  String get windowBackground => '窗口背景';

  @override
  String get windowBackgroundSubtitle => '侧栏、标题栏和播放栏后方显示的内容';

  @override
  String get windowBackgroundSolid => '纯色';

  @override
  String get windowBackgroundMica => '云母';

  @override
  String get windowBackgroundFrosted => '磨砂';

  @override
  String get popupLook => '弹窗与面板';

  @override
  String get popupLookSubtitle => '磨砂会模糊弹窗、侧栏和媒体库标题栏后方的内容';

  @override
  String get einkModeLabel => '电子墨水屏模式';

  @override
  String get einkModeSubtitle => '高对比度黑白显示，无动画，专为电子墨水屏设计';

  @override
  String get einkModeIntroBody =>
      '专为电子墨水屏设计。应用会切换到高对比度的纯黑白外观，动画会被关闭，播放卡片失去背景，实时服务器连接保持关闭以节省电量。播放和进度仍会正常同步。您的显示设置会被保留，关闭此模式时恢复。';

  @override
  String get einkModeIntroConfirm => '开启';

  @override
  String get backgroundIntensityLabel => '背景强度';

  @override
  String get startScreenLabel => '启动画面';

  @override
  String get startScreenSubtitle => '应用启动时打开的标签页';

  @override
  String get startScreenHome => '首页';

  @override
  String get startScreenLibrary => '媒体库';

  @override
  String get startScreenAbsorb => '正在收听';

  @override
  String get startScreenStats => '统计';

  @override
  String get animationsLabel => '动画';

  @override
  String get animationsDefault => '默认';

  @override
  String get animationsFaster => '更快';

  @override
  String get animationsOff => '关闭';

  @override
  String get animationsDefaultSubtitle => '页面滑动，卡片放大与翻转';

  @override
  String get animationsFasterSubtitle => '同样的动效约用一半时间完成';

  @override
  String get animationsOffSubtitle => '所有页面和切换立即完成';

  @override
  String get hapticFeedback => '触觉反馈';

  @override
  String get hapticFeedbackOnSubtitle => '按下或拖动时提供轻微震动反馈';

  @override
  String get hapticFeedbackOffSubtitle => '按下或拖动时不震动';

  @override
  String get rectangleBookCovers => '矩形书籍封面';

  @override
  String get progressTextSize => '进度文字大小';

  @override
  String get rectangleBookCoversOnSubtitle => '封面以 2:3 的书籍比例显示';

  @override
  String get rectangleBookCoversOffSubtitle => '封面为正方形';

  @override
  String get coverSize => '封面大小';

  @override
  String get coverSizeSubtitle => '媒体库网格中每行容纳的封面数量';

  @override
  String get coverSizeSmall => '小';

  @override
  String get coverSizeMedium => '中';

  @override
  String get coverSizeLarge => '大';

  @override
  String get sectionAbsorbingCards => '收听卡片';

  @override
  String get fullScreenPlayer => '全屏播放器';

  @override
  String get fullScreenPlayerOnSubtitle => '开启 - 播放时以全屏方式打开书籍';

  @override
  String get fullScreenPlayerOffSubtitle => '关闭 - 在卡片视图内播放';

  @override
  String get fullBookScrubber => '全书进度条';

  @override
  String get fullBookScrubberOnSubtitle => '开启 - 可拖动滑块跳转至全书任意位置';

  @override
  String get fullBookScrubberOffSubtitle => '关闭 - 仅显示进度条';

  @override
  String get cardScrubbers => '卡片进度条';

  @override
  String get cardScrubbersBoth => '两者';

  @override
  String get cardScrubbersChapter => '章节';

  @override
  String get cardScrubbersLocked => '已锁定';

  @override
  String get cardScrubbersBothSubtitle => '全书和章节进度条均可拖动';

  @override
  String get cardScrubbersChapterSubtitle => '仅章节进度条可拖动';

  @override
  String get cardScrubbersLockedSubtitle => '仅显示进度，不可拖动';

  @override
  String get bookBarChapterMarks => '章节标记';

  @override
  String get bookBarChapterMarksSubtitle => '在整书进度条上显示各章节的结束位置';

  @override
  String get cardControlShapes => '控制按钮的形状';

  @override
  String get cardControlShapesSubtitle => '在卡片上的快进快退和章节按钮后方加一个形状';

  @override
  String get cardTitleUnderCover => '标题显示在封面下方';

  @override
  String get cardTitleUnderCoverSubtitle => '在卡片上封面的下方显示标题和作者';

  @override
  String get chapterButtonsOnBar => '章节按钮放在章节进度条上';

  @override
  String get chapterButtonsOnBarSubtitle => '将上一章和下一章放在章节进度条的两端';

  @override
  String get chapterButtonsOnBarHint => '为快进快退按钮腾出空间';

  @override
  String get chapterButtonsOnBarHintSubtitle => '章节按钮也可以改放在章节进度条的两端';

  @override
  String get chapterButtonsOnBarHintAction => '移过去';

  @override
  String get speedAdjustedTime => '变速后时间';

  @override
  String get speedAdjustedTimeOnSubtitle => '开启 - 剩余时间会根据播放速度变化';

  @override
  String get speedAdjustedTimeOffSubtitle => '关闭 - 显示原始音频时长';

  @override
  String get buttonLayout => '按钮布局';

  @override
  String get buttonLayoutSubtitle => '卡片上操作按钮的排列方式';

  @override
  String get whenAbsorbed => '当收听完成时';

  @override
  String get whenAbsorbedInfoTitle => '当收听完成时';

  @override
  String get whenAbsorbedInfoContent =>
      '控制当您完成一本书或一集后收听卡片的行为。\n\n已完成的卡片会自动从从您的“正在收听”屏幕中移除。';

  @override
  String get whenAbsorbedSubtitle => '听完一本书或或一集后收听卡片的处理方式';

  @override
  String get whenAbsorbedShowOverlay => '显示覆盖层';

  @override
  String get whenAbsorbedAutoRelease => '自动释放';

  @override
  String get mergeLibraries => '合并媒体库';

  @override
  String get mergeLibrariesInfoTitle => '合并媒体库';

  @override
  String get mergeLibrariesInfoContent =>
      '启用后，“正在收听”界面会将您所有媒体库中正在进行的书籍和播客集中显示在一个视图中。禁用时，仅显示您当前所选媒体库中的项目。';

  @override
  String get mergeLibrariesOnSubtitle => '正在收听页面显示来自所有媒体库的项目';

  @override
  String get mergeLibrariesOffSubtitle => '正在收听页面仅显示当前媒体库';

  @override
  String get queueMode => '队列模式';

  @override
  String get queueModeInfoTitle => '队列模式';

  @override
  String get queueModeInfoOff => '关闭';

  @override
  String get queueModeInfoOffDesc => '当前书籍或单集播放完成后停止播放。';

  @override
  String get queueModeInfoManual => '队列';

  @override
  String get queueModeInfoManualDesc =>
      '你的收听卡片将作为播放列表使用。当一个播放完成时，会自动播放下一个未完成的卡片。通过书籍或单集详情页的\"添加至正在收听\"按钮添加项目，并在收听界面重新排序。';

  @override
  String get queueModeOff => '关闭';

  @override
  String get queueModeManual => '队列';

  @override
  String get queueModeAuto => '自动';

  @override
  String get queueModePlaylist => '播放列表';

  @override
  String get queueModeCollection => '收藏集';

  @override
  String get queueModeInfoPlaylist => '播放队列';

  @override
  String get queueModeInfoPlaylistDesc => '按所选播放列表的顺序播放，跳过已完成的项目，并在列表结束时停止。';

  @override
  String get queuePlaylistPickerTitle => '选择一个播放列表';

  @override
  String get queuePlaylistNone => '没有选择播放列表';

  @override
  String queuePlaylistActiveLabel(String name) {
    return '播放列表：$name';
  }

  @override
  String get queueModePlaylistHint => '在首页打开一个播放列表，即可启动播放列表队列。';

  @override
  String get exit => '退出';

  @override
  String upNext(String label) {
    return '接下来: $label';
  }

  @override
  String get nothingUpNext => '接下来没有内容';

  @override
  String get showUpNextLabel => '在收听页面显示“接下来”';

  @override
  String get openSeries => '打开系列';

  @override
  String get openPlaylist => '打开播放列表';

  @override
  String get openCollection => '打开收藏集';

  @override
  String get playlistPlayAction => '播放列表';

  @override
  String get playlistAllFinished => '全部听完';

  @override
  String get queueModeBooks => '书籍';

  @override
  String get queueModePodcasts => '播客';

  @override
  String get autoDownloadQueue => '自动下载队列';

  @override
  String get autoDownloadThisSeriesLabel => '自动下载此系列';

  @override
  String get autoDownloadThisShowLabel => '自动下载此播客';

  @override
  String get autoDownloadThisPlaylistLabel => '自动下载此播放列表';

  @override
  String get autoDownloadThisCollectionLabel => '自动下载此收藏集';

  @override
  String autoDownloadQueueOnSubtitle(int count) {
    return '保留接下来 $count 个项目的下载';
  }

  @override
  String get autoDownloadQueueOffSubtitle => '关闭 - 仅手动下载';

  @override
  String get sectionPlayback => '播放';

  @override
  String get sectionMediaControls => '媒体控制';

  @override
  String get defaultSpeed => '默认速度';

  @override
  String get defaultSpeedSubtitle => '新书以此速度开始播放 - 每本书会记住自己的速度';

  @override
  String get skipBack => '快退';

  @override
  String get skipForward => '快进';

  @override
  String get iosLockScreenSkipHint =>
      '锁屏只显示 iOS 有图标的数值（5、10、15、30、45、60、75、90）。其他数值会在按钮上显示 +，但仍按您设置的值快进/快退。';

  @override
  String get longSkipButtons => '长跳转按钮';

  @override
  String get longSkipButtonsOnSubtitle => '开启 - 播放器会显示第二组更大的快进快退按钮';

  @override
  String get longSkipButtonsOffSubtitle => '关闭 - 只有常规的快进快退按钮';

  @override
  String get longSkipBack => '长快退';

  @override
  String get longSkipForward => '长快进';

  @override
  String get chapterSkipTitle => '跳过片头/片尾';

  @override
  String chapterSkipOnSubtitleFormat(String intro, String outro) {
    return '已开启 - 跳过片头 ${intro}s，跳过片尾 ${outro}s';
  }

  @override
  String get chapterSkipOffSubtitle => '已关闭 - 正常播放章节';

  @override
  String get chapterSkipIntro => '跳过片头';

  @override
  String get chapterSkipOutro => '跳过片尾';

  @override
  String get chapterSkipShort => '跳过头尾';

  @override
  String get chapterSkipSheetTitle => '章节跳过';

  @override
  String get chapterSkipPerBookSubtitle => '每一本都会单独记住设置';

  @override
  String get chapterSkipOnStatus => '已开启 · 每一本单独保存';

  @override
  String get chapterSkipHint => '自动跳过每章开头与结尾的固定秒数，改动从下一章开始生效。';

  @override
  String get chapterSkipEnabled => '跳过片头片尾';

  @override
  String get coverShapeDefault => '默认';

  @override
  String get coverShapeSquare => '方形';

  @override
  String get coverShapeRectangle => '矩形';

  @override
  String get coverShapeLabel => '封面形状';

  @override
  String get showSubtitles => '显示副标题';

  @override
  String get showSubtitlesOnSubtitle => '副标题显示在媒体库和首页中的书籍标题下方';

  @override
  String get showSubtitlesOffSubtitle => '关闭 - 仅在书籍详情页显示副标题';

  @override
  String get subtitleVisibilityLabel => '副标题';

  @override
  String get subtitleVisibilityDefault => '默认';

  @override
  String get subtitleVisibilityShow => '显示';

  @override
  String get subtitleVisibilityHide => '隐藏';

  @override
  String currentLibrarySettingsTitle(String name) {
    return '当前媒体库: $name';
  }

  @override
  String get currentLibrarySkipOverride => '自定义跳转时间';

  @override
  String get currentLibrarySkipOverrideOnSubtitle => '开启 - 此媒体库使用自己的跳转时间';

  @override
  String get currentLibrarySkipOverrideOffSubtitle => '关闭 - 此媒体库使用全局跳转时间';

  @override
  String get currentLibrarySpeedOverride => '自定义默认速度';

  @override
  String get currentLibrarySpeedOverrideOnSubtitle =>
      '开启 - 该媒体库中的新项目以各自的默认速度开始';

  @override
  String get currentLibrarySpeedOverrideOffSubtitle => '关闭 - 该媒体库中的新项目使用全局默认速度';

  @override
  String get currentLibrarySpeed => '默认速度';

  @override
  String get currentLibrarySkipBack => '快退';

  @override
  String get currentLibrarySkipForward => '快进';

  @override
  String get chapterProgressInNotification => '通知中显示章节进度';

  @override
  String get chapterProgressOnSubtitle => '开启 - 锁屏显示章节进度';

  @override
  String get chapterProgressOffSubtitle => '关闭 - 锁屏显示全书进度';

  @override
  String get chapterProgressInNotificationIos => '锁屏和 CarPlay 上的章节进度';

  @override
  String get chapterProgressOnSubtitleIos => '开启 - 锁屏和 CarPlay 显示章节进度';

  @override
  String get chapterProgressInNowPlayingBar => '底栏显示章节进度';

  @override
  String get chapterProgressInNowPlayingBarOnSubtitle => '开启 - 底部播放器显示当前章节进度';

  @override
  String get chapterProgressInNowPlayingBarOffSubtitle => '关闭 - 底部播放器显示整本书进度';

  @override
  String get nowPlayingText => '正在播放文本';

  @override
  String get nowPlayingTextSubtitle => '选择媒体控件每行显示的内容';

  @override
  String get nowPlayingTopLine => '第一行';

  @override
  String get nowPlayingSecondLine => '第二行';

  @override
  String get nowPlayingNotShown => '不显示';

  @override
  String get nowPlayingTopLineRequired => '第一行至少需要一项内容';

  @override
  String get nowPlayingPieceChapter => '章节';

  @override
  String get nowPlayingPieceTitle => '书名';

  @override
  String get nowPlayingPieceNarrator => '朗读者';

  @override
  String get nowPlayingPieceSeries => '系列';

  @override
  String get nowPlayingPiecePercent => '书籍百分比';

  @override
  String get nowPlayingPieceChapterNumber => '章节编号';

  @override
  String get nowPlayingPieceTimeLeft => '剩余时间';

  @override
  String nowPlayingChapterNumber(int number, int total) {
    return '第 $number/$total 章';
  }

  @override
  String nowPlayingTimeLeft(String time) {
    return '剩余 $time';
  }

  @override
  String get bookDockBadgePending => '待处理';

  @override
  String get bookDockBadgeExtracting => '正在读取文件';

  @override
  String get bookDockBadgeFetching => '正在查询';

  @override
  String get bookDockBadgeError => '错误';

  @override
  String get bookDockNeedsReview => '需要审核';

  @override
  String get bookDockNoMatch => '无匹配';

  @override
  String get bookDockApplied => '已应用';

  @override
  String get bookDockNotApplied => '找到的详情未使用';

  @override
  String get bookDockNoDestination => '未设置目标位置';

  @override
  String get bookDockNoAuthor => '暂无作者';

  @override
  String get bookDockLookUpAgain => '重新查询';

  @override
  String get bookDockLookingUp => '正在重新查询详情';

  @override
  String get bookDockLookUpFailed => '无法查询详情';

  @override
  String get bookDockProposedChanges => '建议的更改';

  @override
  String get bookDockNoChanges => '尚未在线找到详情';

  @override
  String get bookDockStillReading => '服务器仍在读取此文件';

  @override
  String get bookDockRoleBook => '图书';

  @override
  String get bookDockRoleCover => '封面';

  @override
  String get bookDockRoleMetadata => '元数据';

  @override
  String get bookDockRoleExtra => '附加文件';

  @override
  String get bookDockFieldTitle => '标题';

  @override
  String get bookDockFieldSubtitle => '副标题';

  @override
  String get bookDockFieldAuthors => '作者';

  @override
  String get bookDockFieldSeries => '系列';

  @override
  String get bookDockFieldPublisher => '出版社';

  @override
  String get bookDockFieldYear => '年份';

  @override
  String get bookDockFieldLanguage => '语言';

  @override
  String get bookDockFieldIsbn => 'ISBN';

  @override
  String bookDockMatch(int percent) {
    return '匹配度 $percent%';
  }

  @override
  String bookDockFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String bookDockGoesTo(String library) {
    return '归入$library';
  }

  @override
  String bookDockChangedFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个字段',
      one: '1 个字段',
    );
    return '$_temp0';
  }

  @override
  String bookDockFilesInEntry(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '此条目中有 $count 个文件',
      one: '此条目中有 1 个文件',
    );
    return '$_temp0';
  }

  @override
  String bookDockAdded(String date) {
    return '添加于 $date';
  }

  @override
  String get bookDockAddToLibrary => '添加到媒体库';

  @override
  String get bookDockUseFound => '使用找到的详情';

  @override
  String get bookDockRemoveTitle => '从图书坞移除？';

  @override
  String get bookDockRemoveFailed => '无法移除此文件';

  @override
  String get bookDockPickLibrary => '添加到哪个媒体库？';

  @override
  String get bookDockNoLibraries => '你的账户无法向媒体库添加图书';

  @override
  String get bookDockFileFailed => '无法将此文件添加到媒体库';

  @override
  String get bookDockDuplicateBody => '该媒体库中已存在同名文件。要将其从图书坞移除吗？';

  @override
  String get bookDockDetailsUpdated => '详情已更新';

  @override
  String get bookDockUseFoundFailed => '没有可用的已找到详情';

  @override
  String bookDockRemoveBody(String title) {
    return '这将从服务器上删除 $title。';
  }

  @override
  String bookDockRemoved(String title) {
    return '已将 $title 从图书坞移除';
  }

  @override
  String bookDockFiled(String title, String library) {
    return '已将 $title 添加到 $library';
  }

  @override
  String bookDockFileFailedReason(String reason) {
    return '无法添加此文件：$reason';
  }

  @override
  String bookDockDuplicateTitle(String library) {
    return '已存在于 $library';
  }

  @override
  String get bomatchSearchAll => '搜索所有来源';

  @override
  String get bomatchSearching => '正在搜索...';

  @override
  String get bomatchSearchFailed => '无法搜索匹配项。请检查网络后重试。';

  @override
  String get bomatchNoResults => '未找到匹配项';

  @override
  String get bomatchStrong => '高度匹配';

  @override
  String get bomatchPossible => '可能匹配';

  @override
  String get bomatchSourceTimeout => '超时';

  @override
  String get bomatchSourceBusy => '繁忙';

  @override
  String get bomatchSourceFailed => '失败';

  @override
  String get bomatchLinked => '已关联';

  @override
  String get bomatchSameIsbn => '相同 ISBN';

  @override
  String get bomatchFewDetails => '信息较少';

  @override
  String get bomatchBack => '全部结果';

  @override
  String get bomatchFillEmpty => '填充空白项';

  @override
  String get bomatchTakeAll => '全部采用';

  @override
  String get bomatchOnlyDifferences => '仅差异';

  @override
  String get bomatchNow => '当前';

  @override
  String get bomatchEmpty => '空';

  @override
  String get bomatchKindNew => '新增';

  @override
  String get bomatchKindChange => '更改';

  @override
  String get bomatchKindSmall => '细微更改';

  @override
  String get bomatchKindSame => '相同';

  @override
  String get bomatchKindNone => '结果中没有';

  @override
  String get bomatchKeep => '保留';

  @override
  String get bomatchUse => '使用';

  @override
  String get bomatchMerge => '合并';

  @override
  String get bomatchReplace => '替换';

  @override
  String get bomatchUseThis => '使用此项';

  @override
  String get bomatchChosen => '已选择';

  @override
  String bomatchOther(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本其他图书',
      one: '1 本其他图书',
    );
    return '$_temp0';
  }

  @override
  String bomatchChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项更改',
      one: '1 项更改',
    );
    return '$_temp0';
  }

  @override
  String bomatchNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项新增',
      one: '1 项新增',
    );
    return '$_temp0';
  }

  @override
  String bomatchApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '应用 $count 项更改',
      one: '应用 1 项更改',
      zero: '应用',
    );
    return '$_temp0';
  }

  @override
  String bomatchOtherSources(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个其他来源',
      one: '1 个其他来源',
    );
    return '$_temp0';
  }

  @override
  String bomatchFrom(String source) {
    return '来自 $source';
  }

  @override
  String get breqTitle => '图书请求';

  @override
  String get breqTabRequest => '请求图书';

  @override
  String get breqTabMine => '我的请求';

  @override
  String get breqTabAll => '所有请求';

  @override
  String get breqNoAccess => '你的账户无法在此服务器上请求图书。';

  @override
  String get breqTitleHint => '书名';

  @override
  String get breqAuthorHint => '作者';

  @override
  String get breqKindAudiobook => '有声书';

  @override
  String get breqKindEbook => '电子书';

  @override
  String get breqKindComic => '漫画';

  @override
  String get breqSearch => '搜索';

  @override
  String get breqSearching => '正在搜索...';

  @override
  String get breqSearchFailed => '无法搜索。请检查网络后重试。';

  @override
  String get breqSearchPrompt => '搜索媒体库中还没有的图书以请求它。';

  @override
  String get breqNoResults => '未找到匹配的图书';

  @override
  String get breqInLibrary => '在你的媒体库中';

  @override
  String get breqYouAsked => '你已请求';

  @override
  String get breqSomeoneAsked => '已被他人请求';

  @override
  String get breqView => '查看';

  @override
  String get breqRequest => '请求';

  @override
  String get breqRequested => '已请求';

  @override
  String get breqAddMeToo => '也算我一份';

  @override
  String get breqLibrary => '媒体库';

  @override
  String get breqLibraryApprover => '由审批人决定';

  @override
  String get breqLibraryChoose => '选择媒体库';

  @override
  String get breqNote => '给审批人的备注';

  @override
  String get breqNoteHint => '关于此请求的任何值得说明的信息';

  @override
  String get breqAutoApproved => '你的请求会立即获批。';

  @override
  String get breqSubmitted => '请求已提交';

  @override
  String get breqJoined => '已将你加入现有请求';

  @override
  String get breqFailed => '无法发送请求';

  @override
  String get breqStatusPending => '待处理';

  @override
  String get breqStatusApproved => '已批准';

  @override
  String get breqStatusRejected => '已拒绝';

  @override
  String get breqStatusCancelled => '已取消';

  @override
  String get breqStatusSearching => '正在搜索';

  @override
  String get breqStatusGrabbed => '已找到资源';

  @override
  String get breqStatusDownloading => '正在下载';

  @override
  String get breqStatusImporting => '正在导入';

  @override
  String get breqStatusNeedsReview => '需要审核';

  @override
  String get breqStatusAvailable => '已可用';

  @override
  String get breqStatusFailed => '失败';

  @override
  String get breqWaitingApproval => '等待批准';

  @override
  String get breqWaitingRelease => '等待选择资源';

  @override
  String get breqLookingForRelease => '正在寻找资源';

  @override
  String get breqStartingDownload => '正在开始下载';

  @override
  String get breqAddingToLibrary => '正在添加到媒体库';

  @override
  String get breqWaitingCheck => '等待人工检查';

  @override
  String get breqReady => '已在媒体库中就绪';

  @override
  String get breqSomethingWrong => '出错了';

  @override
  String get breqShowHidden => '显示已隐藏';

  @override
  String get yirShareWeek => '分享你的本周';

  @override
  String get yirShareMonth => '分享你的本月';

  @override
  String get yirShareYear => '分享你的年度';

  @override
  String get yirTotalTime => '总时长';

  @override
  String get yirDailyAverage => '日均时长';

  @override
  String get yirSessions => '收听次数';

  @override
  String get yirParts => '包含内容';

  @override
  String get yirPartsHint => '拖动以调整顺序';

  @override
  String get yirNumbers => '数字';

  @override
  String get yirChart => '图表';

  @override
  String get yirHowManyBooks => '听了多少本书';

  @override
  String get yirBackground => '背景';

  @override
  String get yirBackgroundColor => '颜色';

  @override
  String get yirBackgroundCover => '书籍封面';

  @override
  String get yirBackgroundPlain => '纯色';

  @override
  String get yirOwnTitle => '自定义标题';

  @override
  String get yirBookOrder => '书籍顺序';

  @override
  String get yirOrderTime => '时长最多';

  @override
  String get yirOrderRating => '你的评分';

  @override
  String get yirOrderMine => '自定义顺序';

  @override
  String get yirArrangeBooks => '排列书籍';

  @override
  String get yirArrangeHint => '拖动喜欢的书籍置顶';

  @override
  String get yirMoveToTop => '移至顶部';

  @override
  String get yirShareStats => '分享你的统计';

  @override
  String get yirWeek => '周';

  @override
  String get yirMonth => '月';

  @override
  String get yirYear => '年';

  @override
  String get yirPastWeek => '过去 7 天';

  @override
  String get yirPastMonth => '过去 30 天';

  @override
  String get yirPastYear => '过去 12 个月';

  @override
  String get yirWeekInReview => '本周回顾';

  @override
  String get yirMonthInReview => '本月回顾';

  @override
  String get yirLayoutDays => '天数';

  @override
  String get yirTopDay => '最忙的一天';

  @override
  String get yirBooks => '书籍';

  @override
  String get yirLoadFailedHere => '无法加载你的统计';

  @override
  String get yirNothingHere => '这些日期还没有记录';

  @override
  String yirBooksCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String yirMinutesListened(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '分钟收听',
      one: '分钟收听',
    );
    return '$_temp0';
  }

  @override
  String yirMinutesRead(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '分钟阅读',
      one: '分钟阅读',
    );
    return '$_temp0';
  }

  @override
  String yirMinutesBoth(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '分钟听读',
      one: '分钟听读',
    );
    return '$_temp0';
  }

  @override
  String get yirLayout => '布局';

  @override
  String get yirLayoutHighlights => '精选';

  @override
  String get yirLayoutCovers => '封面';

  @override
  String get yirLayoutTopBooks => '年度好书';

  @override
  String get yirLayoutMonths => '月份';

  @override
  String get yirShape => '形状';

  @override
  String get yirShapeSquare => '方形';

  @override
  String get yirShapeTall => '竖版';

  @override
  String get yirColor => '颜色';

  @override
  String get yirColorApp => '应用配色';

  @override
  String get yirLightBackground => '浅色背景';

  @override
  String get yirShow => '显示';

  @override
  String get yirShowSplit => '听读占比';

  @override
  String get yirShowMark => 'Absorb 名称';

  @override
  String get yirCount => '统计';

  @override
  String get yirCountAll => '全部';

  @override
  String get yirCountListening => '收听';

  @override
  String get yirCountReading => '阅读';

  @override
  String get yirCountPodcasts => '统计播客';

  @override
  String get yirShortBooks => '排除短篇书籍';

  @override
  String get yirShortBooksHelp => '本年度收听或阅读时长低于该值的书籍将被排除。';

  @override
  String get yirShortOff => '全部保留';

  @override
  String get yirHoursListened => '小时收听';

  @override
  String get yirHoursRead => '小时阅读';

  @override
  String get yirHoursBoth => '小时听读';

  @override
  String get yirBooksFinished => '读完书籍';

  @override
  String get yirDaysActive => '活跃天数';

  @override
  String get yirLongestStreak => '最长连续';

  @override
  String get yirTopMonth => '最佳月份';

  @override
  String get yirListened => '收听';

  @override
  String get yirTopAuthors => '最爱作者';

  @override
  String get yirTopBook => '年度之书';

  @override
  String get yirBooksListened => '已听书籍';

  @override
  String get yirTopNarrator => '最常听的朗读者';

  @override
  String get yirLongestFinished => '最长的已完成书籍';

  @override
  String get yirShare => '分享';

  @override
  String get yirSavePicture => '保存图片';

  @override
  String get yirSaved => '已保存到下载目录';

  @override
  String get yirPictureFailed => '无法生成图片';

  @override
  String get yirMissingWeeks => '部分周未加载，时长可能偏少。';

  @override
  String yirUnderMinutes(int n) {
    return '$n 分钟以内';
  }

  @override
  String yirUnderHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n 小时以内',
      one: '1 小时以内',
    );
    return '$_temp0';
  }

  @override
  String yirDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n 天',
      one: '1 天',
    );
    return '$_temp0';
  }

  @override
  String yirBooksFinishedCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '读完 $n 本书',
      one: '读完 1 本书',
    );
    return '$_temp0';
  }

  @override
  String yirDurH(int h) {
    return '$h小时';
  }

  @override
  String yirDurHM(int h, int m) {
    return '$h小时$m分';
  }

  @override
  String yirDurM(int m) {
    return '$m分';
  }

  @override
  String get breqSort => '排序';

  @override
  String get breqSortStatus => '按状态';

  @override
  String get breqSortDate => '按日期';

  @override
  String get breqHidden => '已隐藏';

  @override
  String get breqMineEmpty => '你还没有请求任何图书。';

  @override
  String get breqAllEmpty => '还没有任何请求。';

  @override
  String get breqLoadFailed => '无法加载请求。';

  @override
  String get breqLoadMore => '加载更多';

  @override
  String get breqApprove => '批准';

  @override
  String get breqReject => '拒绝';

  @override
  String get breqCancel => '取消请求';

  @override
  String get breqHide => '从我的列表隐藏';

  @override
  String get breqUnhide => '在我的列表中显示';

  @override
  String get breqLeave => '退出请求';

  @override
  String get breqDelete => '删除请求';

  @override
  String get breqOpenBook => '打开图书';

  @override
  String get breqInLibraryAction => '已在媒体库中';

  @override
  String get breqInLibraryTitle => '已在媒体库中';

  @override
  String get breqInLibraryBody => '选择满足此请求的书籍。请求将关闭，其下载任务也会停止。';

  @override
  String get breqInLibraryNothing => '未找到书籍';

  @override
  String get breqInLibraryConfirm => '关闭请求';

  @override
  String get breqInLibraryToast => '请求已关闭';

  @override
  String get breqCancelConfirm => '取消此请求？正在进行的下载也会停止。';

  @override
  String get breqDeleteConfirm => '删除此请求？此操作无法撤销。';

  @override
  String get breqRejectTitle => '拒绝请求';

  @override
  String get breqRejectReason => '原因（可选）';

  @override
  String get breqApproveTitle => '批准请求';

  @override
  String get breqApproveLibraryNeeded => '选择这本书要加入的媒体库。';

  @override
  String get breqApprovedToast => '请求已批准';

  @override
  String get breqRejectedToast => '请求已拒绝';

  @override
  String get breqCancelledToast => '请求已取消';

  @override
  String get breqHiddenToast => '已从你的列表隐藏';

  @override
  String get breqRestoredToast => '已回到你的列表';

  @override
  String get breqDeletedToast => '请求已删除';

  @override
  String get breqLeftToast => '你已退出此请求';

  @override
  String get breqActionFailed => '无法更新请求';

  @override
  String get breqFactRequestedBy => '请求者';

  @override
  String get breqFactRequestedOn => '请求时间';

  @override
  String get breqFactLibrary => '媒体库';

  @override
  String get breqFactDecidedBy => '决定者';

  @override
  String get breqFactNote => '请求者的备注';

  @override
  String get breqFactDecisionNote => '决定备注';

  @override
  String get breqFactAlsoWanted => '也想请求的人';

  @override
  String get breqLibraryCta => '请求图书';

  @override
  String get breqSettingsSubtitle => '索取媒体库中还没有的图书';

  @override
  String get navHoldBookRequests => '图书请求';

  @override
  String breqLibraryDefault(String library) {
    return '默认（$library）';
  }

  @override
  String breqFailedReason(String reason) {
    return '无法发送请求：$reason';
  }

  @override
  String breqBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String breqDownloadingPercent(int percent) {
    return '正在下载，$percent%';
  }

  @override
  String breqAddedTo(String library) {
    return '已添加到 $library';
  }

  @override
  String breqRejectedWithNote(String note) {
    return '已拒绝：$note';
  }

  @override
  String breqFailedWithReason(String reason) {
    return '失败：$reason';
  }

  @override
  String breqRequestedBy(String name) {
    return '请求者：$name';
  }

  @override
  String breqActionFailedReason(String reason) {
    return '无法更新请求：$reason';
  }

  @override
  String breqFooterCta(String query) {
    return '请求「$query」';
  }

  @override
  String breqCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个请求',
      one: '1 个请求',
      zero: '没有请求',
    );
    return '$_temp0';
  }

  @override
  String get breqFindRelease => '查找资源';

  @override
  String get breqTryAnotherRelease => '尝试其他资源';

  @override
  String get breqApproveAndFind => '批准并查找资源';

  @override
  String get breqReviewButton => '审核下载';

  @override
  String get breqStopDownload => '停止下载';

  @override
  String get breqStopDownloadConfirm => '停止此下载？请求将回到已批准状态，以便重新选择资源。';

  @override
  String get breqDiscardImport => '丢弃下载';

  @override
  String get breqDiscardConfirm => '丢弃此下载？请求将被标记为失败，可用其他资源重新尝试。';

  @override
  String get breqFileAnyway => '添加到媒体库';

  @override
  String get breqFiledToast => '已添加到媒体库';

  @override
  String get breqDiscardedToast => '下载已丢弃';

  @override
  String get breqStoppedToast => '下载已停止';

  @override
  String get breqGrabTitle => '下载此资源？';

  @override
  String get breqGrab => '下载';

  @override
  String get breqGrabbed => '下载已开始';

  @override
  String get breqGrabFailed => '无法开始该下载';

  @override
  String get breqReleaseVipWarning => '此站点仅允许 VIP 账户下载。';

  @override
  String get breqReleaseNoBookFile => '此资源中没有 BookOrbit 能添加到媒体库的图书文件。';

  @override
  String get breqReleaseCheckFailed => '无法检查此资源的内容。请重试或另选一个。';

  @override
  String get breqCheckingRelease => '正在检查文件...';

  @override
  String get breqSearchAgain => '重新搜索';

  @override
  String get breqSearchTerms => '搜索词';

  @override
  String get breqIsbnHint => '留空则按书名和作者搜索';

  @override
  String get breqSearchingIndexers => '正在搜索你的索引器。最多可能需要一分钟。';

  @override
  String get breqReleasesFailed => '无法搜索资源。';

  @override
  String get breqNoSourcesSetUp => 'BookOrbit 中未设置任何搜索来源。';

  @override
  String get breqNoSourcesOn => 'BookOrbit 中的所有搜索来源都已关闭。';

  @override
  String get breqNoSourceCarries => '你的搜索来源都没有这类图书。';

  @override
  String get breqNoReleases => '未找到资源。请尝试其他搜索词。';

  @override
  String get breqFromCache => '来自最近的搜索';

  @override
  String get breqIndexerUnauthorized => '登录失败';

  @override
  String get breqIndexerThrottled => '繁忙';

  @override
  String get breqIndexerTimeout => '超时';

  @override
  String get breqIndexerUnreachable => '无法访问';

  @override
  String get breqIndexerNoMedium => '没有此类内容';

  @override
  String get breqIndexerError => '失败';

  @override
  String get breqSortBest => '最佳匹配';

  @override
  String get breqSortSeeders => '做种者';

  @override
  String get breqSortSize => '大小';

  @override
  String get breqSortNewest => '最新';

  @override
  String get breqFreeleech => '免费';

  @override
  String get breqVipOnly => '仅限 VIP';

  @override
  String get breqAlreadyGrabbed => '此前已下载';

  @override
  String get breqReasonIsbn => 'ISBN';

  @override
  String get breqReasonTitle => '标题';

  @override
  String get breqReasonAuthor => '作者';

  @override
  String get breqReasonUnknownFormat => '未知格式';

  @override
  String get breqReasonExpectedSize => '大小';

  @override
  String get breqReasonSuspiciousSize => '异常大小';

  @override
  String get breqReasonFreeleech => '免费';

  @override
  String get breqReasonSeveralBooks => '多本图书';

  @override
  String get breqReviewTitle => '等待检查的下载';

  @override
  String get breqReviewFailed => '无法加载下载详情。';

  @override
  String get breqReviewDockGone => '下载的文件已不在图书坞中。';

  @override
  String get breqReviewNoLibrary => '此请求没有可添加图书的媒体库。';

  @override
  String breqGrabFailedReason(String reason) {
    return '无法开始该下载：$reason';
  }

  @override
  String breqReleaseCheckFailedReason(String reason) {
    return '无法检查此资源的内容：$reason';
  }

  @override
  String breqReleasesFailedReason(String reason) {
    return '无法搜索资源：$reason';
  }

  @override
  String breqReviewFailedReason(String reason) {
    return '无法加载下载详情：$reason';
  }

  @override
  String breqReleaseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个资源',
      one: '1 个资源',
      zero: '没有资源',
    );
    return '$_temp0';
  }

  @override
  String breqFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String breqReviewFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String breqSeeders(int seeders, int leechers) {
    return '$seeders 个做种者，$leechers 个下载者';
  }

  @override
  String breqScore(int score) {
    return '评分 $score';
  }

  @override
  String breqReasonPreferredFormat(String format) {
    return '首选 $format';
  }

  @override
  String breqReasonFormat(String format) {
    return '$format';
  }

  @override
  String breqReasonSeeders(String count) {
    return '$count 个做种者';
  }

  @override
  String breqReviewScore(int score, int threshold) {
    return '匹配评分 $score。评分达到 $threshold 及以上的下载会自动添加。';
  }

  @override
  String breqReviewRequested(String value) {
    return '请求：$value';
  }

  @override
  String breqReviewImported(String value) {
    return '已下载：$value';
  }

  @override
  String get breqKindBoth => '两者';

  @override
  String get breqEbookLibrary => '电子书媒体库';

  @override
  String get breqAudiobookLibrary => '有声书媒体库';

  @override
  String get breqRequestBoth => '同时请求两者';

  @override
  String get breqAddMeToBoth => '两者都算我一份';

  @override
  String get breqRequestEbook => '请求电子书';

  @override
  String get breqRequestAudiobook => '请求有声书';

  @override
  String get breqAddMeEbook => '电子书请求算我一份';

  @override
  String get breqAddMeAudiobook => '有声书请求算我一份';

  @override
  String get breqPairSubmitted => '已请求电子书和有声书';

  @override
  String get breqPairOneJoined => '已请求两者。其中一项已在处理中，因此已将你加入该请求';

  @override
  String get breqJoinedBoth => '已将你加入两个请求';

  @override
  String get breqJoinsOwned => '已请求。它将合并到媒体库中已有的副本';

  @override
  String get speedBookmarkInControls => '媒体控制中的速度和书签';

  @override
  String get speedBookmarkOnSubtitle => '开启 - 通知显示速度和书签；章节跳转保留在 Android Auto 中';

  @override
  String get speedBookmarkOffSubtitle =>
      '关闭 - 通知显示章节跳转；速度和书签保留在 Android Auto 中';

  @override
  String get lockSeekBar => '锁定搜索栏';

  @override
  String get lockSeekBarOnSubtitle => '开启 - 通知、锁屏和车载中的进度条显示进度但不可拖动';

  @override
  String get lockSeekBarOffSubtitle => '关闭 - 可拖动通知、锁屏和车载中的进度条以跳转';

  @override
  String get autoRewindOnResume => '恢复播放时自动倒退';

  @override
  String autoRewindOnSubtitle(String min, String max) {
    return '开启 - 根据暂停时长倒回 $min 秒至 $max 秒';
  }

  @override
  String get autoRewindOffSubtitle => '关闭';

  @override
  String get rewindRange => '倒回范围';

  @override
  String get rewindAfterPausedFor => '暂停后倒回';

  @override
  String get rewindAnyPause => '任何暂停';

  @override
  String get rewindAlwaysLabel => '始终';

  @override
  String get rewindAlwaysDescription => '每次恢复播放都倒回，即使是短暂中断';

  @override
  String rewindAfterDescription(String seconds) {
    return '仅在暂停 $seconds 秒以上时倒回';
  }

  @override
  String get chapterBarrier => '自动倒回跨越章节';

  @override
  String get chapterBarrierOnSubtitle => '开启 - 倒回时可进入上一章';

  @override
  String get chapterBarrierOffSubtitle => '关闭 - 倒回最多退到当前章节开头';

  @override
  String get rewindInstant => '立即';

  @override
  String rewindPause(String duration) {
    return '暂停 $duration';
  }

  @override
  String get rewindNoRewind => '不倒回';

  @override
  String rewindSeconds(String seconds) {
    return '倒回 $seconds 秒';
  }

  @override
  String get sectionSleepTimer => '睡眠定时器';

  @override
  String get sleep => '睡眠';

  @override
  String get sleepTimer => '睡眠定时器';

  @override
  String get shakeDuringSleepTimer => '睡眠定时器期间摇一摇';

  @override
  String get shakeOff => '关闭';

  @override
  String get shakeAddTime => '添加时间';

  @override
  String get shakeReset => '重置';

  @override
  String get shakeAdds => '摇一摇添加';

  @override
  String get sleepAddAmount => '添加的时间量';

  @override
  String shakeAddsValue(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get shakeSensitivity => '摇一摇灵敏度';

  @override
  String get shakeSensitivityVeryLow => '非常低';

  @override
  String get shakeSensitivityLow => '低';

  @override
  String get shakeSensitivityMedium => '中';

  @override
  String get shakeSensitivityHigh => '高';

  @override
  String get shakeSensitivityVeryHigh => '非常高';

  @override
  String get buttonDuringSleepTimer => '缓和提醒期间的耳机按钮';

  @override
  String get buttonDuringSleepTimerHint => '在最后的缓和提醒阶段，按一次会重置定时器而非暂停。快速双击仍可跳转。';

  @override
  String get resetTimerOnPause => '暂停时重置定时器';

  @override
  String get resetTimerOnPauseOnSubtitle => '恢复播放时，定时器从完整时长重新开始';

  @override
  String get resetTimerOnPauseOffSubtitle => '定时器从上次停止的位置继续';

  @override
  String get fadeVolumeBeforeSleep => '睡前渐弱音量';

  @override
  String get fadeVolumeOnSubtitle => '在最后30秒逐渐降低音量';

  @override
  String get fadeVolumeOffSubtitle => '定时器结束时立即停止播放';

  @override
  String get autoSleepTimer => '自动睡眠定时器';

  @override
  String autoSleepTimerOnSubtitle(String start, String end, int duration) {
    return '$start - $end - $duration 分钟';
  }

  @override
  String get autoSleepTimerOffSubtitle => '在指定时间段内自动启动睡眠定时器';

  @override
  String get windowStart => '开始时间';

  @override
  String get windowEnd => '结束时间';

  @override
  String get timerDuration => '定时器时长';

  @override
  String get timer => '定时器';

  @override
  String get endOfChapter => '章节结束';

  @override
  String sleepAfterChapters(int count, String label) {
    return '在 $count $label后睡眠';
  }

  @override
  String get addMoreTime => '添加时间';

  @override
  String get cancelTimer => '取消定时器';

  @override
  String chaptersLeftCount(int count) {
    return '剩余 $count 章';
  }

  @override
  String chaptersShortCount(int count) {
    return '$count 章';
  }

  @override
  String get sectionDownloadsAndStorage => '下载与存储';

  @override
  String get downloadOverWifiOnly => '下载所用网络';

  @override
  String get downloadOverWifiOnSubtitle => '仅限 Wi-Fi 下载';

  @override
  String get downloadOverWifiOffSubtitle => '任意网络下载';

  @override
  String get autoDownloadOnWifi => 'Wi-Fi 下自动下载';

  @override
  String get autoDownloadOnWifiInfoTitle => 'Wi-Fi 下自动下载';

  @override
  String get autoDownloadOnWifiInfoContent =>
      '当您开始在线播放书籍时，系统会在后台同步下载完整内容，无需手动操作即可实现离线收听。后台下载将严格遵循上方的“下载网络设置”，若您希望在移动网络下也能自动下载，请将其设置为“任意网络”。';

  @override
  String get autoDownloadOnWifiOnSubtitle => '在 Wi-Fi 下开始流式播放时，书籍将在后台下载';

  @override
  String get autoDownloadOnWifiOffSubtitle => '关闭';

  @override
  String get concurrentDownloads => '同时下载数';

  @override
  String get autoDownload => '自动下载';

  @override
  String get autoDownloadSubtitle => '在系列或播客详情页单独启用';

  @override
  String get autoDownloadEnabledFor => '已开启的项目';

  @override
  String get autoDownloadEnabledForNone => '暂无';

  @override
  String get autoDownloadSourceUnnamed => '尚未加载';

  @override
  String get keepNext => '保留接下来';

  @override
  String get keepNextInfoTitle => '保留接下来';

  @override
  String get keepNextInfoContent =>
      '要保留下载的项目数量，包括你当前正在收听的项目。例如，\"保留接下来3个\"意味着当前书籍加上系列或播客中的下2本将保持下载状态。';

  @override
  String get deleteAbsorbedDownloads => '删除已完成的下载';

  @override
  String get deleteAbsorbedDownloadsInfoTitle => '删除已完成的下载';

  @override
  String get deleteAbsorbedDownloadsInfoContent =>
      '启用后，在 Absorb 中听完的已下载书籍或剧集会自动从此设备删除。如果你在网页端或其他设备上听完，保存在此设备上的下载不会被删除。';

  @override
  String get deleteAbsorbedOnSubtitle => '已完成项目将被移除以节省空间';

  @override
  String get deleteAbsorbedOffSubtitle => '关闭 - 保留已完成的下载';

  @override
  String get downloadLocation => '下载位置';

  @override
  String get storageUsed => '已用存储';

  @override
  String storageUsedByDownloads(String size) {
    return '下载已使用 $size';
  }

  @override
  String storageFreeOfTotal(String free, String total) {
    return '总计 $total，可用 $free';
  }

  @override
  String get manageDownloads => '管理下载';

  @override
  String get manageDownloadsSubtitle => '查看、暂停、继续或删除本机下载';

  @override
  String get downloadsPaused => '已暂停';

  @override
  String get downloadsPause => '暂停';

  @override
  String get downloadsResume => '继续';

  @override
  String get downloadsManageTracks => '分集管理';

  @override
  String get downloadsStoredExternally => '存储于外部存储';

  @override
  String get downloadsNoPerTrackSaf => '保存到外部存储的下载不支持单集删除。';

  @override
  String get downloadsTrackDeleteTitle => '删除这一集？';

  @override
  String downloadsTrackDeleteContent(String title) {
    return '要将\"$title\"从本机移除吗？该集的播放将停止。';
  }

  @override
  String downloadsSummary(int count, String size) {
    return '$count 个下载 · $size';
  }

  @override
  String get downloadsEbookOnlyCached => '仅缓存';

  @override
  String get downloadsEbookExported => '已导出';

  @override
  String get downloadsSort => '排序';

  @override
  String get downloadsSortTitle => '标题';

  @override
  String get downloadsSortSize => '大小';

  @override
  String get downloadsSortRecent => '最近下载';

  @override
  String get downloadsSearchHint => '搜索下载';

  @override
  String get downloadsNoResults => '没有匹配的下载';

  @override
  String get downloadsResumeAll => '全部继续';

  @override
  String get downloadsDeleteAll => '全部删除';

  @override
  String get downloadsDeleteAllContent => '要将所有已暂停的下载从本机移除吗？';

  @override
  String get downloadsManageFiles => '文件管理';

  @override
  String get downloadsAudioFiles => '音频文件';

  @override
  String get downloadsPlayFromHere => '从这一集开始播放';

  @override
  String get downloadsGapSkipped => '已删除的集在播放时会跳过';

  @override
  String downloadsDeleteTracksCount(int count) {
    return '删除 $count 集？';
  }

  @override
  String selectRange(int start, int end) {
    return '选集（$start-$end）';
  }

  @override
  String get streamingCache => '流式缓存';

  @override
  String get streamingCacheInfoTitle => '流式缓存';

  @override
  String get streamingCacheInfoContent =>
      '将流式播放的音频和电子书页面块缓存到磁盘，快退或回看时无需重新下载；达到大小限制时移除最旧文件。关闭时不保留，与完全下载的书籍分开。';

  @override
  String get streamingCacheOff => '关闭';

  @override
  String get streamingCacheOffSubtitle => '关闭 - 音频不缓存，电子书块仅本次会话保留';

  @override
  String streamingCacheOnSubtitle(int size) {
    return '$size MB - 最近流式播放的音频与电子书页面将缓存到磁盘';
  }

  @override
  String get clearCache => '清除缓存';

  @override
  String get streamingCacheCleared => '流式缓存已清除';

  @override
  String get appCache => '进度缓存';

  @override
  String appCacheHint(String size) {
    return '$size 书架、网格、阅读进度和播放会话缓存。使用时会自动重新下载。';
  }

  @override
  String get appCacheConfirm => '要删除所有书架、网格、阅读进度和播放会话缓存吗？它们会在使用时自动重新下载。';

  @override
  String get appCacheCleared => '进度缓存已清除';

  @override
  String get clearCacheHint => '封面、进度、流媒体和残留，分别清理。';

  @override
  String get clearCacheSheetTitle => '缓存清理';

  @override
  String get clearCacheSheetSubtitle => '选择要清理的内容。之后使用时会自动重新生成。';

  @override
  String get cacheCovers => '封面缓存';

  @override
  String get cacheCoversHint => '已下载的书籍、系列、作者封面及桌面组件封面副本。';

  @override
  String get cacheAppDataHint => '书架、网格、阅读进度和播放会话缓存。';

  @override
  String get cacheStreamingHint => '近期流式播放的音频和电子书页面块会缓存到本地避免重复下载。';

  @override
  String get clearAllCaches => '缓存清理';

  @override
  String get clearAllCachesConfirm => '要清除全部缓存吗？它们会在使用时自动重新生成。';

  @override
  String get cacheAllCleared => '全部缓存已清除';

  @override
  String get coverCacheCleared => '封面缓存已清除';

  @override
  String get cacheSystemCacheLabel => '缓存大小';

  @override
  String get cacheSystemDataLabel => '用户数据';

  @override
  String get cacheSystemStatsHint => '安卓系统针对本应用报告的数值。';

  @override
  String get cacheCodeCacheLabel => '代码缓存';

  @override
  String get cacheTilesSumLabel => '所列分类合计';

  @override
  String get cacheExports => '残留缓存';

  @override
  String get cacheExportsHint => '分享卡片、剪辑音频、转录文件、电子书文件、更新包等。';

  @override
  String get exportsCleared => '残留缓存已清除';

  @override
  String get sectionLibrary => '媒体库';

  @override
  String get hideEbookOnlyTitles => '隐藏仅含电子书的标题';

  @override
  String get hideEbookOnlyOnSubtitle => '隐藏没有音频文件的书籍';

  @override
  String get hideEbookOnlyOffSubtitle => '关 - 显示所有媒体库项目';

  @override
  String get audibleRatings => 'Audible 评分';

  @override
  String get audibleRatingsOnSubtitle => '开启 - 书籍详情显示 Audible 评分';

  @override
  String get audibleRatingsOffSubtitle => '关闭 - 不查询 Audible，也不显示星级';

  @override
  String get homeCardsOpenDetails => '在主页打开详情';

  @override
  String get homeCardsOpenDetailsOnSubtitle => '点按「继续收听」或「继续阅读」卡片将打开其详情';

  @override
  String get homeCardsOpenDetailsOffSubtitle => '点按「继续收听」或「继续阅读」卡片将从上次位置继续播放';

  @override
  String get showGoodreadsButton => '显示 Goodreads 按钮';

  @override
  String get showGoodreadsOnSubtitle => '书籍详情页显示 Goodreads 的链接';

  @override
  String get showGoodreadsOffSubtitle => '关 - 隐藏 Goodreads 按钮';

  @override
  String get sectionPermissions => '权限';

  @override
  String get sectionPermissionsSubtitle => '通知与电池优化权限';

  @override
  String get notifications => '通知';

  @override
  String get notificationsSubtitle => '用于下载进度和播放控制';

  @override
  String get notificationsAlreadyEnabled => '通知权限已启用';

  @override
  String get unrestrictedBattery => '无限制电池权限';

  @override
  String get unrestrictedBatterySubtitle => '防止 Android 终止后台播放';

  @override
  String get batteryAlreadyUnrestricted => '电池优化已关闭';

  @override
  String get sectionIssuesAndSupport => '问题与支持';

  @override
  String get sectionIssuesAndSupportSubtitle => '使用提示、问题反馈与日志';

  @override
  String get bugsAndFeatureRequests => '问题反馈';

  @override
  String get bugsAndFeatureRequestsSubtitle => '在 GitHub 上提交问题';

  @override
  String get joinDiscord => '加入 Discord';

  @override
  String get joinDiscordSubtitle => '社区、支持与更新';

  @override
  String get contact => '联系我们';

  @override
  String get contactSubtitle => '通过邮件发送设备信息';

  @override
  String get enableLogging => '启用日志记录';

  @override
  String get enableLoggingOnSubtitle => '开启 - 日志保存到文件（重启生效）';

  @override
  String get enableLoggingOffSubtitle => '关闭 - 不捕获日志';

  @override
  String get loggingEnabledSnackbar => '日志记录已启用 - 重启应用以开始捕获';

  @override
  String get loggingDisabledSnackbar => '日志记录已禁用 - 重启应用以停止捕获';

  @override
  String get sendLogs => '发送日志';

  @override
  String get sendLogsSubtitle => '以附件形式分享日志文件';

  @override
  String failedToShare(String error) {
    return '分享失败: $error';
  }

  @override
  String get clearLogs => '清除日志';

  @override
  String get logsCleared => '日志已清除';

  @override
  String get clearLogsQuestion => '清除日志？';

  @override
  String get clearLogsContent => '此操作无法撤销。如果之后可能需要，请先发送日志。';

  @override
  String get sectionAdvanced => '高级';

  @override
  String get localServer => '本地服务器';

  @override
  String get localServerInfoTitle => '本地服务器';

  @override
  String get localServerInfoContent =>
      '如果你在家运行 Audiobookshelf 服务器，可以在此设置本地/局域网 URL。Absorb 在检测到您处于家庭网络时会自动切换到更快的本地连接，而在外出时则回退到远程 URL。';

  @override
  String get localServerOnConnectedSubtitle => '已连通本地服务器';

  @override
  String get localServerOnRemoteSubtitle => '已启用 - 正在使用远程服务器';

  @override
  String get localServerOffSubtitle => '在家庭 Wi-Fi 下自动切换到局域网服务器';

  @override
  String get localServerUrlLabel => '本地服务器 URL';

  @override
  String get localServerUrlHint => '192.168.1.100';

  @override
  String get localServerUrlEmptyPrompt => '请输入本地服务器地址';

  @override
  String get localServerUrlNotConnectedTitle => '未连接到本地服务器';

  @override
  String get localServerUrlSetSnackbar => '本地服务器 URL 已设置 - 当处于家庭网络时将自动连接';

  @override
  String get disableAudioFocus => '禁用音频焦点';

  @override
  String get disableAudioFocusInfoTitle => '音频焦点';

  @override
  String get disableAudioFocusInfoContent =>
      '默认情况下，Android 一次只给一个应用音频“焦点” - 当 Absorb 播放时，其他音频（音乐、视频）会暂停。禁用音频焦点可让 Absorb 与其他应用同时播放。无论此设置如何，来电时始终会暂停播放。';

  @override
  String get disableAudioFocusOnSubtitle => '开启 - 与其他音频同时播放（来电时仍会暂停）';

  @override
  String get disableAudioFocusOffSubtitle => '关闭 - Absorb 播放时其他音频暂停';

  @override
  String get restartRequired => '需要重启';

  @override
  String get restartRequiredContent => '音频焦点更改需要完全重启应用才能生效。立即关闭应用？';

  @override
  String get closeApp => '关闭应用';

  @override
  String get trustAllCertificates => '信任所有证书';

  @override
  String get trustAllCertificatesInfoTitle => '自签名证书';

  @override
  String get alignChaptersTracks => '对齐章节与音轨';

  @override
  String get alignChaptersTracksInfoTitle => '对齐章节与音轨';

  @override
  String get alignChaptersTracksInfoContent =>
      '服务器的“自动检测媒体库变化”功能发现音频文件变化并更新音轨后不会重建章节：例如删除了一集音频，章节里仍会保留那一集，播放时就显示它的标题但播的是下一集的内容。开启后，应用收到该检测产生的对应书籍更新时，若章节数与音轨数不一致且章节时间线明显超出或不足，会按「每条音轨一章」在服务器上重建这本书的章节（标题取音频文件名；起止按该书的音轨时长累计），并更新本地缓存。只处理自动检测媒体库变化触发的更新，不响应手动编辑章节或其他更新。播放中若服务器章节或文件列表变化，只要能按文件 inode 对应到当前音轨，就会保持原音频继续播放并自动刷新本地章节列表、进度和正在播放标题；只有当前播放文件被删除、替换或无法对应时，才保留旧章节到下次起播。单个整文件内自动识别的章节永远不会被扁平化或覆盖。';

  @override
  String get alignChaptersTracksOnSubtitle => '开启 - 自动检测媒体库变化后按该书音轨重建章节';

  @override
  String get alignChaptersTracksOffSubtitle => '关闭 - 不自动修改服务器章节';

  @override
  String get mp3IndexSeeking => 'MP3 索引定位';

  @override
  String get mp3IndexSeekingInfoTitle => 'MP3 索引定位';

  @override
  String get mp3IndexSeekingInfoContent =>
      '仅当您的 MP3 文件无法定位到正确位置时才启用此选项。定位不准通常来自可变比特率（VBR）MP3。索引定位会在读取文件时建立精确的时间映射，因此跳转到大型 MP3 的末尾附近可能需要片刻 - 尤其是在流式播放时，因为需要读取文件到该位置。此设置在下次书籍或播客单集开始播放时生效。';

  @override
  String get mp3IndexSeekingOnSubtitle => '开启 - 对 VBR MP3 文件进行精确定位';

  @override
  String get mp3IndexSeekingOffSubtitle => '关闭 - 常规定位';

  @override
  String get trustAllCertificatesInfoContent =>
      '如果你的 Audiobookshelf 服务器使用自签名证书或自定义根 CA，请启用此选项。启用后，Absorb 将跳过所有连接的 TLS 证书验证。仅在您信任当前网络环境时启用。';

  @override
  String get trustAllCertificatesOnSubtitle => '开启 - 接受所有证书';

  @override
  String get trustAllCertificatesOffSubtitle => '关闭 - 仅接受受信任的证书';

  @override
  String get supportTheDev => '支持开发者';

  @override
  String get buyMeACoffee => '请我喝杯咖啡';

  @override
  String appVersionFormat(String version) {
    return 'Absorb v$version';
  }

  @override
  String betaLabel(int number) {
    return 'Beta $number';
  }

  @override
  String appVersionWithServerFormat(String version, String serverVersion) {
    return 'Absorb v$version  -  服务器 $serverVersion';
  }

  @override
  String get backupAndRestore => '备份与恢复';

  @override
  String get backupAndRestoreSubtitle => '将所有设置保存到文件或从文件恢复';

  @override
  String get backUp => '备份';

  @override
  String get restore => '恢复';

  @override
  String get allBookmarks => '所有书签';

  @override
  String get allBookmarksSubtitle => '查看所有书籍的书签';

  @override
  String get switchAccount => '切换账户';

  @override
  String get addAccount => '添加账户';

  @override
  String get logOut => '退出登录';

  @override
  String get includeLoginInfoTitle => '包含登录信息？';

  @override
  String get includeLoginInfoContent =>
      '你是否希望在备份中包含所有已保存账号的登录凭据？\n\n这会让在新设备上恢复变得容易，但文件中将包含您的身份验证令牌。';

  @override
  String get noSettingsOnly => '否，仅设置';

  @override
  String get yesIncludeAccounts => '是，包含账户';

  @override
  String get backupSavedWithAccounts => '备份已保存（包含账户）';

  @override
  String get backupSavedSettingsOnly => '备份已保存（仅设置）';

  @override
  String backupFailed(String error) {
    return '备份失败: $error';
  }

  @override
  String get restoreBackupTitle => '恢复备份？';

  @override
  String get restoreBackupContent => '这将用备份中的值替换您当前的所有设置。';

  @override
  String fromAbsorbVersion(String version) {
    return '来自 Absorb v$version';
  }

  @override
  String restoreAccountsChip(int count) {
    return '$count 个账户';
  }

  @override
  String restoreBookmarksChip(int count) {
    return '$count 本书的书签';
  }

  @override
  String get restoreCustomHeadersChip => '自定义请求头';

  @override
  String get invalidBackupFile => '无效的备份文件';

  @override
  String get settingsRestoredSuccessfully => '设置恢复成功';

  @override
  String restoreFailed(String error) {
    return '恢复失败: $error';
  }

  @override
  String get logOutTitle => '退出登录？';

  @override
  String get logOutContent => '这将使你退出登录。你的下载内容将保留在本设备上。';

  @override
  String get signOut => '退出登录';

  @override
  String get changePasswordTitle => '修改密码';

  @override
  String get changePasswordSubtitle => '安全地更新您的 Audiobookshelf 密码';

  @override
  String get currentPassword => '当前密码';

  @override
  String get newPassword => '新密码';

  @override
  String get confirmNewPassword => '确认新密码';

  @override
  String get passwordChangeEffect =>
      '修改密码会使您的其他 Audiobookshelf 会话退出登录。本设备保持登录。';

  @override
  String get passwordFieldsRequired => '请填写所有密码字段';

  @override
  String get passwordsDoNotMatch => '两次输入的新密码不一致';

  @override
  String get passwordChanged => '密码已修改。其他已登录设备已断开连接。';

  @override
  String get passwordInvalid => '当前密码不正确';

  @override
  String get passwordChangeUnsupported => '该服务器版本不支持在 Absorb 中安全地修改密码';

  @override
  String get passwordChangeFailed => '无法修改您的密码';

  @override
  String get otherUserPasswordResetWarning => '修改此密码会使该用户在所有设备上退出登录。';

  @override
  String get manageSessionsTitle => '已登录设备';

  @override
  String get manageSessionsSubtitle => '查看并移除 Audiobookshelf 会话';

  @override
  String get sessionsCurrent => '当前设备';

  @override
  String get sessionsUnknownDevice => '未知设备';

  @override
  String sessionsLastActive(String date) {
    return '最近活跃于 $date';
  }

  @override
  String get sessionsNone => '无活跃会话';

  @override
  String get sessionsLoadMore => '加载更多';

  @override
  String get sessionsUnsupported => '会话管理需要 Audiobookshelf 2.36 或更高版本。';

  @override
  String get sessionsLoadFailed => '无法加载已登录设备';

  @override
  String get sessionsLegacyNotice => '此登录没有刷新会话，因此 Absorb 无法在列表中识别此设备。';

  @override
  String get sessionsRemove => '让设备退出登录';

  @override
  String get sessionsRemoveTitle => '让此设备退出登录？';

  @override
  String get sessionsRemoveContent => '这会移除其刷新会话。其当前的访问权限可能仍有效，直至该短期令牌过期。';

  @override
  String get sessionsRemoved => '设备已退出登录';

  @override
  String get sessionsRemoveFailed => '无法让该设备退出登录';

  @override
  String get sessionsSignOutAll => '让所有设备退出登录';

  @override
  String get sessionsSignOutAllTitle => '让所有设备退出登录？';

  @override
  String get sessionsSignOutAllContent => '这会移除所有刷新会话，包括本设备的。现有访问令牌在过期前可能仍有效。';

  @override
  String podcastScheduleServerTime(String timeZone) {
    return '更新计划使用服务器时间（$timeZone）';
  }

  @override
  String get podcastScheduleServerTimeUnknown => '更新计划使用服务器时间';

  @override
  String get editServerAddressTitle => '编辑服务器地址';

  @override
  String editServerAddressSubtitle(String username) {
    return '更新 $username 的地址。如果您的服务器地址发生变化，请使用此选项 - 它仍是同一台服务器，只是换了个 URL。您的统计和下载会保留。';
  }

  @override
  String get editServerAddressUpdated => '服务器地址已更新';

  @override
  String get editServerAddressFailed => '无法更新服务器地址';

  @override
  String get editServerAddressAction => '编辑服务器地址';

  @override
  String get editServerConnectionTitle => '编辑服务器连接';

  @override
  String editServerConnectionSubtitle(String username) {
    return '更新 $username 的服务器地址和自定义请求头。您的统计和下载会保留。';
  }

  @override
  String get editServerConnectionAction => '编辑服务器连接';

  @override
  String get editServerConnectionUpdated => '服务器连接已更新';

  @override
  String get editServerConnectionFailed => '无法更新服务器连接';

  @override
  String get editCustomHeadersDescription =>
      '用于 Cloudflare 隧道或反向代理。这些请求头仅适用于此已保存的账户。';

  @override
  String get removeAccountAction => '移除账户';

  @override
  String get removeAccountTitle => '移除账户？';

  @override
  String removeAccountContent(String username, String server) {
    return '从已保存账户中移除 $server 上的 $username？\n\n您可以稍后通过重新登录来再次添加。';
  }

  @override
  String get switchAccountTitle => '切换账户？';

  @override
  String switchAccountContent(String username, String server) {
    return '切换到 $server 上的 $username？\n\n你当前的播放将停止，应用将重新加载另一个账户的数据。';
  }

  @override
  String get switchButton => '切换';

  @override
  String get downloadLocationSheetTitle => '下载位置';

  @override
  String get downloadLocationSheetSubtitle => '选择有声读物的保存位置';

  @override
  String get currentLocation => '当前位置';

  @override
  String get existingDownloadsWarning => '现有的下载内容会保留在其当前位置。只有新的下载内容才会使用新路径。';

  @override
  String get chooseFolder => '选择文件夹';

  @override
  String get openFolder => '打开文件夹';

  @override
  String get chooseDownloadFolder => '选择下载文件夹';

  @override
  String get downloadLocationPromptTitle => '选择下载保存位置';

  @override
  String get downloadLocationPromptBody =>
      '下载内容默认保存在应用内部存储中。清理应用数据或卸载应用时,这些下载会被删除。\n\n建议选择手机上的公共文件夹(如「下载」目录)作为默认下载位置,这样即使清除应用数据,下载的文件也会保留。';

  @override
  String get keepDefaultDownloadLocation => '保持默认';

  @override
  String get storagePermissionDenied => '存储权限已被永久拒绝 - 请在应用设置中启用';

  @override
  String get openSettings => '打开设置';

  @override
  String get storagePermissionRequired => '自定义下载位置需要存储权限';

  @override
  String get cannotWriteToFolder => '无法写入该文件夹 - 请选择其他位置或在系统设置中授予文件访问权限';

  @override
  String downloadLocationSetTo(String label) {
    return '下载位置已设置为 $label';
  }

  @override
  String get resetToDefault => '重置为默认';

  @override
  String get resetToDefaultStorage => '重置为默认存储';

  @override
  String legacyDownloadsNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个下载项位于旧的自定义文件夹中，已无法再打开。请重新下载或忽略此提示。',
      one: '1 个下载项位于旧的自定义文件夹中，已无法再打开。请重新下载或忽略此提示。',
    );
    return '$_temp0';
  }

  @override
  String get redownload => '重新下载';

  @override
  String get redownloadStarted => '正在重新下载';

  @override
  String get dismiss => '忽略';

  @override
  String migrateDownloadsToFolder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '移动 $count 个已有下载到新文件夹？',
      one: '移动 1 个已有下载到新文件夹？',
    );
    return '$_temp0';
  }

  @override
  String migrateDownloadsToInternal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将 $count 个已有下载移回默认位置？',
      one: '将 1 个已有下载移回默认位置？',
    );
    return '$_temp0';
  }

  @override
  String get keepDownloadsInPlace => '不迁移';

  @override
  String get moveDownloads => '迁移';

  @override
  String get migrateDownloadsTitle => '是否迁移已下载内容？';

  @override
  String get migrateDownloadsHint =>
      '迁移会把已有下载移动到新位置,之后继续在此播放使用。不迁移则保留在原位置,只有新下载使用新位置。';

  @override
  String get migratingDownloads => '正在迁移下载…';

  @override
  String migrateCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已迁移 $count 个下载',
      one: '已迁移 1 个下载',
    );
    return '$_temp0';
  }

  @override
  String get existingDownloadsFoundTitle => '发现已有下载';

  @override
  String existingDownloadsRecognized(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已识别 $count 本之前下载的书',
      one: '已识别 1 本之前下载的书',
    );
    return '$_temp0';
  }

  @override
  String existingDownloadsUnrecognized(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个文件夹含无法识别的音频',
      one: '有 1 个文件夹含无法识别的音频',
    );
    return '$_temp0';
  }

  @override
  String get tipsAndHiddenFeatures => '技巧与隐藏功能';

  @override
  String get tipsSubtitle => '充分利用 Absorb';

  @override
  String get adminTitle => '服务器管理';

  @override
  String get adminTasksTitle => '服务器活动';

  @override
  String adminTasksRunning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个任务正在运行',
      one: '1 个任务正在运行',
    );
    return '$_temp0';
  }

  @override
  String get adminTasksRecent => '最近的服务器活动';

  @override
  String get adminTasksEmpty => '没有正在运行的服务器任务';

  @override
  String adminTaskScanSummary(int added, int updated, int missing) {
    return '新增 $added - 更新 $updated - 缺失 $missing';
  }

  @override
  String get adminServer => '服务器';

  @override
  String get adminVersion => '版本';

  @override
  String get adminUsers => '用户';

  @override
  String get adminOnline => '在线';

  @override
  String get adminBackup => '备份';

  @override
  String get adminPurgeCache => '清除缓存';

  @override
  String get adminManage => '管理';

  @override
  String adminUsersSubtitle(int userCount, int onlineCount) {
    return '$userCount 个账户 - $onlineCount 人在线';
  }

  @override
  String get adminPodcasts => '播客';

  @override
  String get adminPodcastsSubtitle => '搜索、添加和管理节目';

  @override
  String get adminScan => '扫描';

  @override
  String get adminScanning => '正在扫描...';

  @override
  String get adminMatchAll => '匹配全部';

  @override
  String get adminMatching => '正在匹配...';

  @override
  String get adminMatchAllTitle => '匹配所有项目？';

  @override
  String adminMatchAllContent(String name) {
    return '为 $name 中的所有项目匹配元数据？这可能需要一些时间。';
  }

  @override
  String adminScanStarted(String name) {
    return '已开始扫描 $name';
  }

  @override
  String get adminBackupCreated => '备份已创建';

  @override
  String get adminBackupFailed => '备份失败';

  @override
  String get adminCachePurged => '缓存已清除';

  @override
  String get adminRmab => 'ReadMeABook';

  @override
  String get adminRmabSubtitle => '在应用中打开';

  @override
  String get adminRmabAdd => '添加 ReadMeABook 集成';

  @override
  String get adminRmabUrlTitle => 'ReadMeABook URL';

  @override
  String get adminRmabUrlHelp => '粘贴包含登录令牌的 URL。在 RMAB 的管理 -> 用户中生成。';

  @override
  String get adminRmabUrlHint => 'https://rmab.example.com/?token=...';

  @override
  String get adminRmabInvalidUrl => '请输入有效的 http(s) URL';

  @override
  String get adminRmabSaved => '已保存 ReadMeABook';

  @override
  String get adminRmabRemoved => '已移除 ReadMeABook';

  @override
  String get adminRmabReload => '重新加载';

  @override
  String get adminRmabLoadFailed => '无法加载 ReadMeABook，请检查 URL。';

  @override
  String get adminRmabConnected => '已连接';

  @override
  String get adminRmabAskAdmin => '请向您的服务器管理员获取登录 URL';

  @override
  String get adminRmabUrlHelpUser =>
      '请向您的服务器管理员获取登录 URL，管理员可在 RMAB 的管理 -> 用户中生成。';

  @override
  String get adminRmabSettingsInfo =>
      'ReadMeABook 是一个用于请求和下载有声书的自托管服务，需要由您的服务器管理员安装和设置。';

  @override
  String get rmabConfigTitle => '连接 ReadMeABook';

  @override
  String get rmabConfigExplainerAdmin =>
      'ReadMeABook 是一个用于请求有声读物的自托管服务。请在 RMAB 的“管理后台 > 设置 > API”下生成 API 令牌，然后粘贴服务器 URL 和令牌。Absorb 不托管或下载任何内容，它只是向您的服务器发送请求。';

  @override
  String get rmabConfigExplainerUser =>
      'ReadMeABook 是一个用于请求有声读物的自托管服务。请向您的服务器管理员索要 RMAB URL 和 API 令牌。Absorb 不托管或下载任何内容，它只是向您的服务器发送请求。';

  @override
  String get rmabConfigLearnMore => '了解更多关于 ReadMeABook 的信息';

  @override
  String get rmabConfigBaseUrlLabel => 'RMAB 服务器 URL';

  @override
  String get rmabConfigBaseUrlHint => 'https://rmab.example.com';

  @override
  String get rmabConfigTokenLabel => 'API 令牌';

  @override
  String get rmabConfigTokenHint => 'rmab_...';

  @override
  String get rmabConfigLegacyUrlLabel => 'Web UI 登录 URL（可选）';

  @override
  String get rmabConfigLegacyUrlHint => 'https://rmab.example.com/?token=...';

  @override
  String get rmabConfigLegacyUrlHelp =>
      '粘贴您的自动登录 URL，以便“在浏览器视图中打开”能直接登录。留空则使用常规登录。';

  @override
  String get rmabConfigHeadersHelp =>
      '随每次 ReadMeABook 请求发送的额外请求头，适用于 Cloudflare Access 等反向代理。';

  @override
  String get rmabConfigConnect => '连接';

  @override
  String get rmabConfigDisconnect => '断开连接';

  @override
  String get rmabConfigOpenWebView => '在浏览器视图中打开';

  @override
  String rmabConfigConnectedAs(String name) {
    return '已以 $name 身份连接';
  }

  @override
  String get rmabConfigErrorInvalidUrl => '请输入有效的 http(s) URL';

  @override
  String get rmabConfigErrorMissingToken => '请输入您的 API 令牌';

  @override
  String get rmabConfigErrorUnauthorized => '服务器拒绝了令牌';

  @override
  String get rmabConfigErrorForbidden => '此令牌无权执行该操作';

  @override
  String get rmabConfigErrorNetwork => '无法连接 RMAB。请检查 URL。';

  @override
  String get rmabConfigErrorGeneric => '无法连接';

  @override
  String get rmabConfigSavedSnackbar => 'ReadMeABook 已连接';

  @override
  String get rmabConfigDisconnectedSnackbar => 'ReadMeABook 已断开';

  @override
  String get rmabRequestCta => '通过 ReadMeABook 请求';

  @override
  String get rmabSearchHeader => '通过 ReadMeABook 请求';

  @override
  String get rmabSearchHint => '按标题或作者搜索';

  @override
  String get rmabSearchEmpty => '您的 ReadMeABook 服务器上没有匹配项';

  @override
  String get rmabSearchError => '无法搜索 ReadMeABook';

  @override
  String get rmabSearchPrompt => '输入标题或作者进行搜索';

  @override
  String get rmabSearchFooterPrompt => '想找点别的？';

  @override
  String rmabSearchFooterCta(String query) {
    return '在 ReadMeABook 中搜索「$query」';
  }

  @override
  String get rmabBookDetailExplainer =>
      '此请求将通过您的 ReadMeABook 服务器发送，由管理员审核并处理。您可以在 ReadMeABook 磁贴下的“我的请求”中跟踪进度。';

  @override
  String get rmabBookAlreadyAvailable => '已在您的媒体库中';

  @override
  String get rmabBookAlreadyRequested => '已请求';

  @override
  String get rmabRequestSubmitting => '正在提交…';

  @override
  String get rmabRequestSent => '请求已发送';

  @override
  String get rmabRequestErrorAlreadyAvailable => '已在您的媒体库中';

  @override
  String get rmabRequestErrorBeingProcessed => '正在处理中';

  @override
  String get rmabRequestErrorDuplicate => '您已经请求过此内容';

  @override
  String get rmabRequestErrorValidation => '无法发送请求';

  @override
  String get rmabRequestErrorUserNotFound => '令牌用户已不存在。请重新连接 ReadMeABook。';

  @override
  String get rmabRequestErrorIgnored => '此书在您的忽略列表中';

  @override
  String get rmabRequestErrorGeneric => '无法发送请求';

  @override
  String get rmabRequestErrorTokenRejected => '服务器拒绝了令牌。请重新连接 ReadMeABook。';

  @override
  String get rmabMyRequestsTab => '我的请求';

  @override
  String get rmabSetupTab => '设置';

  @override
  String get rmabMyRequestsEmpty => '您还没有请求任何书籍';

  @override
  String get rmabMyRequestsError => '无法加载请求';

  @override
  String get rmabMyRequestsRefresh => '刷新';

  @override
  String get rmabRequestDetailTitle => '请求详情';

  @override
  String get rmabRequestDetailStatus => '状态';

  @override
  String get rmabRequestDetailRequestedOn => '请求时间';

  @override
  String get rmabRequestDetailCompletedOn => '完成时间';

  @override
  String get rmabRequestDetailProgress => '进度';

  @override
  String get rmabStatusActive => '进行中';

  @override
  String get rmabStatusWaiting => '等待中';

  @override
  String get rmabStatusAvailable => '可获取';

  @override
  String get rmabStatusDownloaded => '已下载';

  @override
  String get rmabStatusFailed => '失败';

  @override
  String get rmabStatusCancelled => '已取消';

  @override
  String get rmabStatusDenied => '已拒绝';

  @override
  String get rmabStatusUnknown => '未知';

  @override
  String narratedBy(String narrator) {
    return '朗读者: $narrator';
  }

  @override
  String get onAudible => '在 Audible 上';

  @override
  String percentComplete(String percent) {
    return '已完成 $percent%';
  }

  @override
  String get absorbing => '收听中...';

  @override
  String get absorbAgain => '重新收听';

  @override
  String get absorb => '收听';

  @override
  String get ebookOnlyNoAudio => '仅电子书 - 无音频';

  @override
  String get absorbAudioNotDownloaded => '音频未下载';

  @override
  String get absorbAudioNotDownloadedEbookOnly => '音频未下载，仅有电子书';

  @override
  String get fullyAbsorbed => '已完成';

  @override
  String get fullyAbsorbAction => '标记为已完成';

  @override
  String get fullyAbsorbAllAction => '全部标记为已完成';

  @override
  String get removeFromAbsorbing => '从收听中移除';

  @override
  String get addToAbsorbing => '添加到收听中';

  @override
  String get absorbNext => '接下来收听';

  @override
  String get absorbNextAdded => '已加入正在收听，排在下一位';

  @override
  String get absorbLast => '最后收听';

  @override
  String get absorbNextHint => '排在当前播放内容之后';

  @override
  String get absorbLastHint => '排在列表末尾';

  @override
  String get removedFromAbsorbing => '已从收听中移除';

  @override
  String get addedToAbsorbing => '已添加到收听中';

  @override
  String get removeFromContinueListening => '移出继续收听';

  @override
  String get removedFromContinueListening => '已从“继续收听”中移出';

  @override
  String get removeFromContinueReading => '移出继续阅读';

  @override
  String get removedFromContinueReading => '已从“继续阅读”中移出';

  @override
  String get sessionAdd => '添加会话';

  @override
  String sessionListenedFor(String duration) {
    return '收听 $duration';
  }

  @override
  String sessionReadFor(String duration) {
    return '阅读 $duration';
  }

  @override
  String get sessionStartLabel => '开始于';

  @override
  String get sessionAdded => '会话已添加';

  @override
  String get sessionAddFailed => '无法添加该会话';

  @override
  String get removeSeriesFromContinueSeries => '从继续收听中移除';

  @override
  String get removedSeriesFromContinueSeries => '已从继续收听中移除';

  @override
  String get couldNotUpdate => '无法更新，请重试';

  @override
  String get addToPlaylist => '添加到播放列表';

  @override
  String get addToCollection => '添加到收藏集';

  @override
  String get downloadEbook => '下载电子书';

  @override
  String get downloadEbookAgain => '重新下载电子书';

  @override
  String get resetProgress => '重置进度';

  @override
  String get lookupLocalMetadata => '查找本地元数据';

  @override
  String get reLookupLocalMetadata => '重新查找本地元数据';

  @override
  String get clearLocalMetadata => '清除本地元数据';

  @override
  String get searchOnGoodreads => '在 Goodreads 上搜索';

  @override
  String get editServerDetails => '编辑服务器详情';

  @override
  String get encodeTab => '转码';

  @override
  String get codec => '编码器';

  @override
  String get bitrate => '比特率';

  @override
  String get channels => '声道';

  @override
  String get mono => '单声道';

  @override
  String get stereo => '立体声';

  @override
  String get startM4bEncode => '开始 M4B 转码';

  @override
  String get encodeStarted => 'M4B 转码已开始';

  @override
  String get encodeFailed => '无法开始转码';

  @override
  String get encodeFinished => 'M4B 转码已完成';

  @override
  String get currentlyLabel => '当前:';

  @override
  String encodeOutputPathNote(String path) {
    return '转码完成的 M4B 将放入您的有声读物文件夹: $path/';
  }

  @override
  String encodeBackupNote(String itemId) {
    return '您原始音频文件的备份将存储在: /metadata/cache/items/$itemId/。请定期清理项目缓存。';
  }

  @override
  String get encodeTimeNote => '转码最多可能需要 30 分钟。';

  @override
  String get encodeRescanNote => '如果您已禁用文件夹监视器，之后需要重新扫描这本有声读物。';

  @override
  String get aboutSection => '关于';

  @override
  String chaptersCount(int count) {
    return '章节 ($count)';
  }

  @override
  String audioTracksCount(int count) {
    return '音频音轨 ($count)';
  }

  @override
  String libraryFilesCount(int count) {
    return '媒体库文件 ($count)';
  }

  @override
  String get chapters => '章节';

  @override
  String get noChaptersBook => '这本书没有章节';

  @override
  String get noChaptersPodcast => '此播客没有章节';

  @override
  String get failedToLoad => '加载失败';

  @override
  String startedDate(String date) {
    return '开始于 $date';
  }

  @override
  String finishedDate(String date) {
    return '完成于 $date';
  }

  @override
  String andCountMore(int count) {
    return '还有 $count 个';
  }

  @override
  String get markAsFullyAbsorbedQuestion => '标记为已完成？';

  @override
  String get markAsFullyAbsorbedContent => '这将把你的进度设置为100%，如果这本书正在播放则停止播放。';

  @override
  String get markedAsFinishedNiceWork => '已标记为完成 - 干得漂亮！';

  @override
  String get failedToUpdateCheckConnection => '更新失败 - 请检查您的网络连接';

  @override
  String get markedFinishedWillSync => '已标记为读完 - 联网后将自动同步';

  @override
  String get markAsNotFinishedQuestion => '标记为未完成？';

  @override
  String get markAsNotFinishedContent => '这将清除完成状态，但保留你当前的位置。';

  @override
  String get unmark => '取消标记';

  @override
  String get markedAsNotFinishedBackAtIt => '已标记为未完成 - 继续加油！';

  @override
  String get resetProgressQuestion => '重置进度？';

  @override
  String get resetProgressListeningAndReading => '你的收听进度和阅读进度都会回到 0%。';

  @override
  String get resetProgressListening => '你的收听进度会回到 0%。';

  @override
  String get resetProgressReading => '你的阅读进度会回到 0%。';

  @override
  String get resetProgressMarksUnread => '这本书同时会被标记为未读。';

  @override
  String get resetProgressCantUndo => '此操作无法撤销。';

  @override
  String get progressResetFreshStart => '进度已重置 - 全新开始！';

  @override
  String get clearLocalMetadataQuestion => '清除本地元数据？';

  @override
  String get clearLocalMetadataContent => '这将删除本地存储的元数据并恢复为服务器上的内容。';

  @override
  String get localMetadataCleared => '本地元数据已清除';

  @override
  String get saveEbook => '保存电子书';

  @override
  String get noEbookFileFound => '未找到电子书文件';

  @override
  String get readerFailedToOpen => '无法打开 PDF';

  @override
  String get readerStreamHint => '流式阅读 PDF 需要连接你的服务器。请检查网络后重试。';

  @override
  String get bookmark => '书签';

  @override
  String get bookmarks => '书签';

  @override
  String bookmarksWithCount(int count) {
    return '书签 ($count)';
  }

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get noBookmarksYet => '暂无书签';

  @override
  String get longPressBookmarkHint => '长按书签按钮快速保存';

  @override
  String get addBookmark => '添加书签';

  @override
  String get editBookmark => '编辑书签';

  @override
  String get titleLabel => '标题';

  @override
  String get noteOptionalLabel => '备注（可选）';

  @override
  String get editLayout => '编辑布局';

  @override
  String get inMenu => '在菜单中';

  @override
  String get bookmarkAdded => '已添加书签';

  @override
  String get startPlayingSomethingFirst => '请先开始播放内容';

  @override
  String get playbackHistory => '播放历史';

  @override
  String get historyLocalTab => '历史';

  @override
  String get historyServerTab => '会话';

  @override
  String get historyNoServerSessions => '此项目暂时没有服务器会话';

  @override
  String get historyServerLoadFailed => '无法加载服务器会话';

  @override
  String get clearHistoryTooltip => '清除历史';

  @override
  String get tapEventToJump => '点击事件跳转到对应位置';

  @override
  String get noHistoryYet => '暂无历史';

  @override
  String jumpedToPosition(String position) {
    return '已跳转到 $position';
  }

  @override
  String get jumpUndoMessage => '已移动播放位置';

  @override
  String get jumpUndoAction => '撤销';

  @override
  String booksInSeriesCount(int count) {
    return '本系列共 $count 本书';
  }

  @override
  String bookNumber(String number) {
    return '第 $number 本';
  }

  @override
  String downloadRemainingCount(int count) {
    return '剩余下载 ($count)';
  }

  @override
  String get downloadAll => '全部下载';

  @override
  String get markAllNotFinished => '全部标记为未完成';

  @override
  String get markAllFinished => '全部标记为已完成';

  @override
  String get markAllNotFinishedQuestion => '全部标记为未完成？';

  @override
  String get fullyAbsorbSeries => '将系列全部标记为已完成？';

  @override
  String get turnAutoDownloadOff => '关闭自动下载';

  @override
  String get turnAutoDownloadOn => '开启自动下载';

  @override
  String get autoDownloadThisSeries => '自动下载此系列？';

  @override
  String get autoDownloadSeriesContent => '边听边自动下载后续书籍。';

  @override
  String get standalone => '独立';

  @override
  String get episodes => '剧集';

  @override
  String get noEpisodesFound => '未找到剧集';

  @override
  String get markFinished => '标记为完成';

  @override
  String get markUnfinished => '标记为未完成';

  @override
  String get allEpisodes => '全部剧集';

  @override
  String get aboutThisEpisode => '关于本集';

  @override
  String get reversePlayOrder => '倒序播放';

  @override
  String selectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String get selectChaptersToDownload => '选择要下载的章节';

  @override
  String startDownloadSelected(int n) {
    return '开始下载（已选 $n）';
  }

  @override
  String get selectAll => '全选';

  @override
  String get deselectAll => '取消全选';

  @override
  String get autoDownloadThisPodcast => '自动下载此播客？';

  @override
  String get autoDownloadPodcastContent => '边听边自动下载后续剧集。';

  @override
  String get download => '下载';

  @override
  String get downloadConfirmTitle => '确认下载';

  @override
  String downloadConfirmContent(String title) {
    return '将“$title”下载到本机？';
  }

  @override
  String chapterDownloadConfirm(int count) {
    return '下载 $count 个章节？';
  }

  @override
  String get deleteDownload => '删除下载';

  @override
  String get casting => '投屏';

  @override
  String get castingTo => '正在投屏到';

  @override
  String get editDetails => '编辑详情';

  @override
  String get quickMatch => '快速匹配';

  @override
  String get quickMatchNoUpdates => '无需更新';

  @override
  String get custom => '自定义';

  @override
  String get authorOptionalLabel => '作者（可选）';

  @override
  String get noResultsFound => '未找到结果。\n请调整搜索条件或提供商。';

  @override
  String get searchForMetadataAbove => '搜索上方的元数据';

  @override
  String get applyThisMatch => '应用此匹配？';

  @override
  String get metadataUpdated => '元数据已更新';

  @override
  String get failedToUpdateMetadata => '元数据更新失败';

  @override
  String get subtitleLabel => '副标题';

  @override
  String get authorLabel => '作者';

  @override
  String get narratorLabel => '朗读者';

  @override
  String get seriesLabel => '系列';

  @override
  String get addSeries => '添加系列';

  @override
  String get removeSeries => '移除系列';

  @override
  String get descriptionLabel => '描述';

  @override
  String get publisherLabel => '出版商';

  @override
  String get yearLabel => '年份';

  @override
  String get genresLabel => '分类';

  @override
  String get tagsLabel => '标签';

  @override
  String get commaSeparated => '逗号分隔';

  @override
  String get asinLabel => 'ASIN';

  @override
  String get isbnLabel => 'ISBN';

  @override
  String get coverImage => '封面图片';

  @override
  String get coverRemove => '移除封面';

  @override
  String get coverRemoveConfirm => '移除这本书的封面？将改用生成的标题卡片。';

  @override
  String get coverRemoved => '封面已移除';

  @override
  String get coverRemoveFailed => '无法移除封面';

  @override
  String get coverUrlLabel => '封面 URL';

  @override
  String get coverUrlHint => 'https://...';

  @override
  String get localMetadata => '本地元数据';

  @override
  String get overrideLocalDisplay => '覆盖本地显示';

  @override
  String get metadataSavedLocally => '元数据已本地保存';

  @override
  String get notes => '笔记';

  @override
  String get newNote => '新建笔记';

  @override
  String get editNote => '编辑笔记';

  @override
  String get noNotesYet => '暂无笔记';

  @override
  String get markdownIsSupported => '支持 Markdown';

  @override
  String get markdownMd => 'Markdown (.md)';

  @override
  String get keepsFormattingIntact => '保留完整格式';

  @override
  String get plainTextTxt => '纯文本 (.txt)';

  @override
  String get simpleTextNoFormatting => '简单文本，无格式';

  @override
  String get untitledNote => '无标题笔记';

  @override
  String get titleHint => '标题';

  @override
  String get noteBodyHint => '写下你的笔记...（支持 Markdown）';

  @override
  String get nothingToPreview => '暂无预览内容';

  @override
  String get audioEnhancements => '音频增强';

  @override
  String get presets => '预设';

  @override
  String get equalizer => '均衡器';

  @override
  String get effects => '效果';

  @override
  String get bassBoost => '低音增强';

  @override
  String get surround => '环绕声';

  @override
  String get loudness => '响度';

  @override
  String get pitch => '音调';

  @override
  String get monoAudio => '单声道音频';

  @override
  String get skipSilence => '跳过静音';

  @override
  String get resetAll => '全部重置';

  @override
  String get collectionNotFound => '未找到收藏集';

  @override
  String get deleteCollection => '删除收藏集';

  @override
  String get deleteCollectionContent => '你确定要删除此收藏集吗？';

  @override
  String get deleteCollectionFailed => '无法删除收藏集';

  @override
  String get deletePermissionRequired => '需要删除权限。请让 root 管理员授予您删除权限。';

  @override
  String get deleteFilesCheckbox => '同时删除服务器上的文件';

  @override
  String get deleteFilesCheckedHint => '文件将从服务器中永久删除。';

  @override
  String get deleteFilesUncheckedHint => '文件保留在服务器上，因此下次媒体库扫描可能会重新添加此内容。';

  @override
  String get deleteFromServerAction => '从服务器删除';

  @override
  String get deleteFromServerTitle => '从服务器删除';

  @override
  String deleteFromServerContent(String title) {
    return '从 Audiobookshelf 中删除「$title」？';
  }

  @override
  String deletedFromServer(String title) {
    return '已删除「$title」';
  }

  @override
  String get deleteFromServerFailed => '无法删除。请检查服务器日志。';

  @override
  String get playlistNotFound => '未找到播放列表';

  @override
  String get deletePlaylist => '删除播放列表';

  @override
  String get deletePlaylistContent => '你确定要删除此播放列表吗？';

  @override
  String get newPlaylist => '新建播放列表';

  @override
  String get playlistNameHint => '播放列表名称';

  @override
  String addedToName(String name) {
    return '已添加到 \"$name\"';
  }

  @override
  String get failedToAdd => '添加失败';

  @override
  String get newCollection => '新建收藏集';

  @override
  String get collectionNameHint => '收藏集名称';

  @override
  String get listsNewCollectionSubtitle => '将图书归入一个你保存的收藏夹';

  @override
  String get listsNewCollectionNeedsBookSubtitle => '至少用一本图书来开始';

  @override
  String get listsNewPlaylistSubtitle => '按顺序排列要收听的图书';

  @override
  String get listsAddBooksNow => '立即添加图书';

  @override
  String get listsPickBooksNext => '接下来你将挑选图书。此服务器上的收藏夹至少需要一本。';

  @override
  String get listsCreate => '创建';

  @override
  String get listsCollectionNeedsBook => '收藏夹至少需要一本图书，因此未创建任何内容。';

  @override
  String get listsCreateFailed => '无法创建';

  @override
  String get castToDevice => '投屏到设备';

  @override
  String get settingsGroupCasting => '投屏';

  @override
  String get castThroughPhoneLabel => '通过本手机投屏';

  @override
  String get castThroughPhoneSubtitle =>
      '适用于投屏设备无法直接访问的服务器。投屏期间手机需保持在同一 Wi-Fi 网络';

  @override
  String get castNarratedUnavailable => '由电子书朗读的图书无法投屏';

  @override
  String get searchingForCastDevices => '正在搜索投屏设备...';

  @override
  String get castDevice => '投屏设备';

  @override
  String get stopCasting => '停止投屏';

  @override
  String get disconnect => '断开连接';

  @override
  String get audioOutput => '音频输出';

  @override
  String get noOutputDevicesFound => '未找到输出设备';

  @override
  String get welcomeToAbsorb => '欢迎使用 Absorb';

  @override
  String get welcomeTagline => '一个 Audiobookshelf 客户端。';

  @override
  String get welcomeAbsorbingTitle => '正在收听';

  @override
  String get welcomeAbsorbingIntro => '我们用 \"absorb\" 代替 \"播放\" 和 \"收听\"。';

  @override
  String get welcomeAbsorbingTabBullet => '正在收听标签页 - 你当前正在收听的内容';

  @override
  String get welcomeAbsorbButtonBullet => 'Absorb 按钮 - 开始播放';

  @override
  String get welcomeFullyAbsorbBullet => 'Fully Absorb - 标记为已完成';

  @override
  String get welcomeGettingAroundTitle => '界面操作';

  @override
  String get welcomeGettingAroundBody =>
      '点击任意封面打开详情。继续收听卡片不一样 - 点击立即播放，长按打开详情。';

  @override
  String get welcomeMakeItYoursTitle => '个性化设置';

  @override
  String get welcomeMakeItYoursBody =>
      '在设置中自定义 Absorb 以符合你的喜好。其中的「技巧与隐藏功能」区块值得一看。';

  @override
  String get getStarted => '开始使用';

  @override
  String get showMore => '显示更多';

  @override
  String get showLess => '显示更少';

  @override
  String get readMore => '阅读更多';

  @override
  String get removeDownloadQuestion => '移除下载？';

  @override
  String get removeDownloadContent => '这将从你的设备中移除。';

  @override
  String get removeWhichDownload => '有声书和电子书都在这台设备上。请选择要移除哪个。';

  @override
  String get downloadRemoved => '下载已移除';

  @override
  String get finished => '已完成';

  @override
  String get saved => '已保存';

  @override
  String coverSavedCount(int saved, int total) {
    return '已保存 $saved/$total';
  }

  @override
  String downloadedChaptersTitle(int saved, int total) {
    return '已下载 $saved/$total 章';
  }

  @override
  String get downloadedAddMore => '下载章节';

  @override
  String get downloadedSelect => '多选';

  @override
  String get downloadedDone => '完成';

  @override
  String get downloadedTapHint => '点击章节可播放；多选后可批量移除';

  @override
  String removeSelectedChapters(int count) {
    return '移除所选 ($count)';
  }

  @override
  String get downloadedRemove => '移除下载';

  @override
  String get selectLibrary => '选择媒体库';

  @override
  String get switchLibraryTooltip => '切换媒体库';

  @override
  String get refreshTooltip => '刷新';

  @override
  String get openNowPlayingTooltip => '打开正在播放';

  @override
  String get previousChapterTooltip => '上一章';

  @override
  String get nextChapterTooltip => '下一章';

  @override
  String get noBooksFound => '未找到书籍';

  @override
  String get userFallback => '用户';

  @override
  String get rootAdmin => '超级管理员';

  @override
  String get admin => '管理员';

  @override
  String get serverAdmin => '服务器管理员';

  @override
  String get serverAdminSubtitle => '管理用户、媒体库和服务器设置';

  @override
  String serverUpdateAvailable(String version) {
    return '服务器有可用更新 $version';
  }

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String hoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String daysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get audible => 'Audible';

  @override
  String get iTunes => 'iTunes';

  @override
  String get openLibrary => '打开媒体库';

  @override
  String get root => 'Root';

  @override
  String get coverPlayPause => '点击封面播放/暂停';

  @override
  String get coverPlayPauseOnSubtitle => '开启 - 点击封面播放/暂停';

  @override
  String get coverPlayPauseOffSubtitle => '关闭 - 使用控制栏中的播放/暂停按钮';

  @override
  String get cardBackground => '卡片背景';

  @override
  String get bookCardsBackground => '书籍卡片';

  @override
  String get bookCardsBackgroundSubtitle => '播放器卡片与书籍详情背后的背景';

  @override
  String get cardBackgroundBlurred => '模糊';

  @override
  String get cardBackgroundGradient => '渐变';

  @override
  String get queueModeMergedSubtitle => '可选择停止播放、按队列接续，或自动播放下一项';

  @override
  String get queueModeSeriesLabel => '系列';

  @override
  String get queueModeShowLabel => '节目';

  @override
  String get queueModeInfoSeries => '系列';

  @override
  String get queueModeInfoSeriesDesc => '自动播放同系列的下一本书，或播客节目的下一集。';

  @override
  String get resetButtonGridQuestion => '确认重置按钮布局？';

  @override
  String get resetButtonGridContent => '这将恢复默认的按钮布局、顺序和开关设置。';

  @override
  String get reset => '重置';

  @override
  String get buttonGridReset => '按钮网格已重置';

  @override
  String get resetButtonGrid => '重置按钮布局';

  @override
  String get chapterBarrierOnRewind => '快进快退不跨越章节';

  @override
  String get chapterBarrierInfoTitle => '章节边界';

  @override
  String get chapterBarrierInfoContent =>
      '倒回和快进都会停在当前章节的开头或结尾，不会跨越到相邻章节。需要换章时请用上一章/下一章按钮。';

  @override
  String get chapterBarrierOnRewindOnSubtitle =>
      '开启 - 快进或倒回会停在当前章节的开头或结尾，不进入相邻章节';

  @override
  String get chapterBarrierOnRewindOffSubtitle => '关闭 - 快进或倒回可以跨越到相邻章节';

  @override
  String get prevChapterJumpBehavior => '上一章按钮';

  @override
  String get prevChapterJumpRestartSubtitle => '关闭 - 仅回到当前章节开头';

  @override
  String get prevChapterJumpDirectSubtitle => '开启 - 直接跳到上一章';

  @override
  String get chaptersConfirmJump => '章节跳转确认';

  @override
  String get chaptersConfirmJumpOnSubtitle => '开启 - 仅在未播放本书时询问';

  @override
  String get chaptersConfirmJumpOffSubtitle => '关闭 - 每次跳转前都询问';

  @override
  String get chapterJumpAutoPlay => '章节跳转后自动播放';

  @override
  String get chapterJumpAutoPlayOnSubtitle => '开启 - 暂停时跳转会直接开始播放';

  @override
  String get chapterJumpAutoPlayOffSubtitle => '关闭 - 暂停时跳转只定位，保持暂停';

  @override
  String get chapterJumpEntry => '章节跳转';

  @override
  String get chapterJumpEntrySubtitle => '上一章跳转方式与跳转确认';

  @override
  String get chapterJumpDirectLabel => '直接跳';

  @override
  String get chapterJumpRestartLabel => '回章首';

  @override
  String autoRewindOnSubtitleFormat(String min, String max) {
    return '开启 - 根据暂停时长倒回 $min 秒至 $max 秒';
  }

  @override
  String get rewindOnSessionStart => '会话开始时倒回';

  @override
  String get rewindOnSessionStartInfoContent =>
      '常规自动倒回会在活动会话中从暂停恢复时触发。此设置会在开始全新会话时额外倒回 - 例如应用被关闭、播放被停止，或您重新打开应用时。\n\n启用后，每次新会话开始播放时都会按最大倒回量倒回，以便您重新听到上次听到的位置。';

  @override
  String rewindOnSessionStartOnSubtitle(String seconds) {
    return '开启 - 新会话开始时倒回 $seconds 秒';
  }

  @override
  String rewindActivationDelayValue(String seconds) {
    return '$seconds 秒以上';
  }

  @override
  String rewindRangeValue(String min, String max) {
    return '$min 秒 – $max 秒';
  }

  @override
  String rewindSecondsPause(String seconds) {
    return '暂停 $seconds 秒';
  }

  @override
  String rewindMinPause(String minutes) {
    return '暂停 $minutes 分钟';
  }

  @override
  String rewindHrPause(String hours) {
    return '暂停 $hours 小时';
  }

  @override
  String get rewindOneHrPause => '暂停 1 小时';

  @override
  String speedValue(String speed) {
    return '${speed}x';
  }

  @override
  String secondsValue(String seconds) {
    return '$seconds 秒';
  }

  @override
  String minutesValue(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get chimeBeforeSleep => '睡前提示音';

  @override
  String get chimeBeforeSleepOnSubtitle => '在定时器即将结束时播放轻柔的提示铃声';

  @override
  String get chimeBeforeSleepOffSubtitle => '睡前无提示音';

  @override
  String get windDownDuration => '缓和提醒时长';

  @override
  String windDownDurationSubtitle(int seconds) {
    return '定时结束$seconds 秒前开始淡出并提示';
  }

  @override
  String fadeVolumeOnSubtitleDynamic(int seconds) {
    return '在最后 $seconds 秒内逐渐降低音量';
  }

  @override
  String autoSleepTimerEnabledSubtitle(
    String start,
    String end,
    String duration,
  ) {
    return '$start – $end · $duration';
  }

  @override
  String get endOfChapterShort => '章节结束';

  @override
  String get endOfChapterOnSubtitle => '在当前章节结束时停止播放';

  @override
  String get endOfChapterOffSubtitle => '使用睡眠定时器';

  @override
  String get showExplicitBadge => '显示敏感内容标记';

  @override
  String get showExplicitBadgeOnSubtitle => '敏感内容会显示 “E” 标记';

  @override
  String get showExplicitBadgeOffSubtitle => '关闭 - 隐藏敏感内容标记';

  @override
  String get finishedBadgeMode => '已完成标记';

  @override
  String get finishedBadgeModeSubtitle => '在封面显示已完成勾选：带文字、仅图标或关闭。';

  @override
  String get finishedBadgeModeText => '带文字';

  @override
  String get finishedBadgeModeIcon => '仅图标';

  @override
  String get finishedBadgeModeOff => '关闭';

  @override
  String get showEbookBadge => '显示电子书徽章';

  @override
  String get showEbookBadgeOnSubtitle => '含电子书的书籍会在封面上显示书本图标';

  @override
  String get showEbookBadgeOffSubtitle => '已关闭 - 不显示电子书徽章';

  @override
  String get libraryFallback => '媒体库';

  @override
  String get preReleaseUpdatesInfoTitle => '预发布更新';

  @override
  String get preReleaseUpdatesInfoContent =>
      '启用后，更新检查器还会通知您 GitHub 上的 alpha 和预发布版本。它们可能不太稳定，但包含最新的功能和修复。';

  @override
  String get includePreReleases => '包含预发布版本';

  @override
  String get includePreReleasesOnSubtitle => '开启 - 检查 alpha 和预发布版本';

  @override
  String get includePreReleasesOffSubtitle => '关闭 - 仅稳定版';

  @override
  String get setTooltip => '设置';

  @override
  String get saveAbsorbBackup => '保存 Absorb 备份';

  @override
  String get checkForUpdate => '检查更新';

  @override
  String get onLatestVersion => '您已是最新版本';

  @override
  String get updateCheckFailed => '无法检查更新';

  @override
  String get autoCheckUpdate => '自动检查新版本';

  @override
  String get autoCheckUpdateOnSubtitle => '开启 - 应用启动时自动检查是否有新版本';

  @override
  String get autoCheckUpdateOffSubtitle => '关闭 - 仅在手动点击“检查更新”时检查';

  @override
  String get openSourceLicenses => '开源许可';

  @override
  String get licensesViewRepository => '查看项目仓库';

  @override
  String get licensesThirdParty => '第三方开源组件';

  @override
  String get licensesBasedOn => '基于原项目 pounat/absorb 修改（原作者 Nathan Poulson）';

  @override
  String get projectWebsite => '项目主页';

  @override
  String get advancedGroupNetwork => '网络与连接';

  @override
  String get advancedGroupFeatures => '功能';

  @override
  String get advancedGroupSystem => '系统与支持';

  @override
  String get updateAvailable => '有可用更新';

  @override
  String get preReleaseAvailable => '有预发布版本可用';

  @override
  String updateDialogContent(String kind, String latest, String current) {
    return '有新的 Absorb $kind 可用: $latest\n\n您当前使用的是 $current。';
  }

  @override
  String get updateKindPreRelease => '预发布';

  @override
  String get updateKindVersion => '版本';

  @override
  String get downloadButton => '直接下载';

  @override
  String get downloadInBrowser => '浏览器下载';

  @override
  String get githubProxyTitle => 'GitHub 加速代理';

  @override
  String get githubProxySubtitle => '更新下载与更新说明经镜像代理加速';

  @override
  String get githubProxyEnabledLabel => '启用代理';

  @override
  String get githubProxyUrlLabel => '代理地址';

  @override
  String get githubProxyUrlHint => 'https://gh-proxy.org';

  @override
  String get githubProxyReset => '重置';

  @override
  String get githubProxyResetDone => '代理地址已重置为默认';

  @override
  String get customizeSettings => '自定义布局';

  @override
  String get updateDownloading => '正在下载更新...';

  @override
  String get updateInstallPermissionDenied =>
      '安装权限被拒绝。请在系统设置中为 Absorb 启用“安装未知应用”。';

  @override
  String get updateOpeningInBrowser => '应用内更新失败，正在打开浏览器';

  @override
  String get sendToEreader => '发送到 E-Reader';

  @override
  String sendingToEreader(String device) {
    return '正在发送到 $device...';
  }

  @override
  String sendToEreaderSuccess(String device) {
    return '已发送到 $device';
  }

  @override
  String get sendToEreaderFailed => '无法发送电子书';

  @override
  String get pickEreaderDevice => '选择设备';

  @override
  String get adminEmail => '邮件';

  @override
  String get adminEmailSubtitle => 'SMTP 和电子阅读器设备';

  @override
  String get smtpSection => 'SMTP';

  @override
  String get smtpSetupGuide => '设置指南';

  @override
  String get smtpHost => '主机';

  @override
  String get smtpPort => '端口';

  @override
  String get smtpSecure => '加密';

  @override
  String get smtpRejectUnauthorized => '拒绝未经授权的 TLS';

  @override
  String get smtpUser => '用户名';

  @override
  String get smtpPass => '密码';

  @override
  String get smtpFromAddress => '发件地址';

  @override
  String get smtpTestAddress => '测试地址';

  @override
  String get smtpSendTest => '发送测试';

  @override
  String get smtpSaveSettings => '保存';

  @override
  String get smtpSaved => '邮件设置已保存';

  @override
  String get smtpSaveFailed => '无法保存邮件设置';

  @override
  String get smtpTestSent => '测试邮件已发送';

  @override
  String get smtpTestFailed => '测试邮件发送失败';

  @override
  String get ereaderDevicesTitle => '电子阅读器设备';

  @override
  String get ereaderDevicesEmpty => '还没有设备。请在下方添加一个。';

  @override
  String get addEreaderDevice => '添加设备';

  @override
  String get editEreaderDevice => '编辑设备';

  @override
  String get deleteEreaderDevice => '删除';

  @override
  String get ereaderDeviceName => '名称';

  @override
  String get ereaderDeviceEmail => '邮箱';

  @override
  String get ereaderAvailability => '谁可以使用此设备';

  @override
  String get ereaderAvailAdminOrUp => '仅限管理员';

  @override
  String get ereaderAvailUserOrUp => '所有用户';

  @override
  String get ereaderAvailGuestOrUp => '所有人';

  @override
  String get ereaderAvailSpecificUsers => '指定用户';

  @override
  String ereaderSpecificUsersN(int count) {
    return '指定用户（$count）';
  }

  @override
  String get ereaderDevicesSaved => '设备已保存';

  @override
  String get ereaderDevicesSaveFailed => '无法保存设备';

  @override
  String libraryCountOne(int count) {
    return '$count 个媒体库';
  }

  @override
  String libraryCountOther(int count) {
    return '$count 个媒体库';
  }

  @override
  String serverVersionLabel(String version) {
    return '服务器 $version';
  }

  @override
  String appVersionServerSuffix(String version) {
    return ' · 服务器 $version';
  }

  @override
  String backupDateFormat(int month, int day, int year) {
    return '$month/$day/$year';
  }

  @override
  String get backupDetailsSeparator => ' · ';

  @override
  String get bookmarksSortedByPositionReversed => '按位置排序（倒序）';

  @override
  String bookmarksJumpShortContent(String title, String position) {
    return '「$title」位于 $position';
  }

  @override
  String get deleteBookmarkQuestion => '删除书签？';

  @override
  String get cardIconsOnlyChip => '仅图标';

  @override
  String get cardMoreInGridChip => '更多';

  @override
  String get cardLayoutHidden => '已隐藏';

  @override
  String get roundNameWake => '屏幕常亮';

  @override
  String get roundNameFind => '在电子书中查找';

  @override
  String get roundNameTranscript => '转写';

  @override
  String cardLayoutLimit(int count) {
    return '卡片上最多显示 $count 个按钮';
  }

  @override
  String cardLayoutLimitBar(int count) {
    return '按钮栏中最多显示 $count 个按钮（含「更多」）';
  }

  @override
  String get speed => '速度';

  @override
  String get details => '详情';

  @override
  String get episodeDetailsLabel => '单集详情';

  @override
  String get bookDetailsLabel => '书籍详情';

  @override
  String get equalizerShort => '均衡器';

  @override
  String get equalizerLabel => '音频增强';

  @override
  String get cast => '投屏';

  @override
  String castingToDevice(String device) {
    return '正在投屏到 $device';
  }

  @override
  String castToDeviceNamed(String device) {
    return '投屏到 $device';
  }

  @override
  String get historyShort => '历史';

  @override
  String atPosition(String position) {
    return '位于 $position';
  }

  @override
  String chaptersChip(int count) {
    return '$count 个章节';
  }

  @override
  String chapterNumber(int number) {
    return '第 $number 章';
  }

  @override
  String kbpsValue(int value) {
    return '$value kbps';
  }

  @override
  String get fileInfoTitle => '文件信息';

  @override
  String fileInfoFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String get fileInfoNone => '这本书没有文件详细信息。';

  @override
  String get fileInfoAudio => '音频';

  @override
  String get fileInfoEbook => '电子书';

  @override
  String get fileInfoOther => '其他文件';

  @override
  String get fileInfoBookOrbitNote => 'BookOrbit 不会报告编码器和码率。';

  @override
  String fileInfoChannels(int count) {
    return '$count 个声道';
  }

  @override
  String get fileInfoCover => '封面';

  @override
  String get fileInfoMetadata => '元数据';

  @override
  String get fileInfoSupplement => '附加文件';

  @override
  String get fileInfoPathCopied => '路径已复制';

  @override
  String get resetMayNotHaveSynced => '重置可能尚未同步 - 请检查您的服务器';

  @override
  String failedToDownloadEbook(int code) {
    return '电子书下载失败（$code）';
  }

  @override
  String get serverReturnedErrorPage => '服务器返回了错误页面，而不是电子书文件';

  @override
  String ebookSaved(String filename) {
    return '已保存: $filename';
  }

  @override
  String errorSavingEbook(String error) {
    return '保存电子书出错: $error';
  }

  @override
  String failedToSaveError(String error) {
    return '保存失败: $error';
  }

  @override
  String get adminBackupsLabel => '备份';

  @override
  String get adminListeningNow => '正在收听';

  @override
  String get adminLibraries => '媒体库';

  @override
  String get adminLibraryShows => '个节目';

  @override
  String get adminLibraryBooks => '本书';

  @override
  String get adminLibraryFolders => '个文件夹';

  @override
  String get adminLibrarySize => '大小';

  @override
  String get adminLibraryDuration => '时长';

  @override
  String adminLibraryIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个缺失或无效的项目',
      one: '1 个缺失或无效的项目',
    );
    return '$_temp0';
  }

  @override
  String get adminLibraryReview => '检查';

  @override
  String get adminMissingTitle => '缺失项目';

  @override
  String adminMissingSubtitle(String library) {
    return '$library 中文件缺失或无法读取的条目';
  }

  @override
  String get adminMissingNone => '没有缺失或无效的项目';

  @override
  String get adminMissingBadge => '缺失';

  @override
  String get adminInvalidBadge => '无效';

  @override
  String get adminMissingDeleteTitle => '移除条目';

  @override
  String adminMissingDeleteOneContent(String title) {
    return '从 Audiobookshelf 中移除「$title」？';
  }

  @override
  String adminMissingDeleteManyContent(int count) {
    return '从 Audiobookshelf 中移除 $count 个条目？';
  }

  @override
  String adminMissingDeleteCount(int count) {
    return '删除 $count';
  }

  @override
  String adminMissingRemovedOne(String title) {
    return '已移除 $title';
  }

  @override
  String adminMissingRemovedMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已移除 $count 个条目',
      one: '已移除 1 个条目',
    );
    return '$_temp0';
  }

  @override
  String get adminMissingDeleteFailed => '无法删除条目';

  @override
  String get adminMatchAction => '匹配';

  @override
  String adminMatchingStarted(String name) {
    return '已开始为 $name 匹配';
  }

  @override
  String get adminMatchFailed => '失败';

  @override
  String adminScanFailed(String name) {
    return '扫描 $name 失败';
  }

  @override
  String get adminPurgeCacheFailed => '失败';

  @override
  String get adminUsersRootBadge => 'root';

  @override
  String get adminUsersAdminBadge => '管理员';

  @override
  String get adminUsersDisabledBadge => '已禁用';

  @override
  String get adminUsersEditUserTooltip => '编辑用户';

  @override
  String get adminUsersOnlineNow => '当前在线';

  @override
  String adminUsersLastSeen(String time) {
    return '最后活跃于 $time';
  }

  @override
  String get adminUsersNever => '从未';

  @override
  String get adminUsersTotal => '总计';

  @override
  String get adminUsersNoReadingActivity => '无收听活动';

  @override
  String get adminUsersLoadingDots => '加载中...';

  @override
  String get adminUsersLoadMoreSessions => '加载更多会话';

  @override
  String get adminUsersNoRecentSessions => '无最近会话';

  @override
  String get adminUsersLibraryProgress => '媒体库进度';

  @override
  String adminUsersLoadMoreRemaining(int count) {
    return '加载更多（还剩 $count 个）';
  }

  @override
  String adminUsersMonthsAgo(int count) {
    return '$count 个月前';
  }

  @override
  String get adminUsersNewUser => '新用户';

  @override
  String get adminUsersEditUser => '编辑用户';

  @override
  String get adminUsersUsername => '用户名';

  @override
  String get adminUsersEnterUsername => '输入用户名';

  @override
  String get adminUsersPassword => '密码';

  @override
  String get adminUsersNewPassword => '新密码';

  @override
  String get adminUsersEnterPassword => '输入密码';

  @override
  String get adminUsersLeaveBlankToKeep => '留空则保持当前';

  @override
  String get adminUsersAccountType => '账户类型';

  @override
  String get adminUsersTypeGuest => '访客';

  @override
  String get adminUsersTypeUser => '用户';

  @override
  String get adminUsersTypeAdmin => '管理员';

  @override
  String get adminUsersStatus => '状态';

  @override
  String get adminUsersAccountActive => '账户启用';

  @override
  String get adminUsersAccountActiveSub => '被禁用的账户无法登录';

  @override
  String get adminUsersLocked => '已锁定';

  @override
  String get adminUsersLockedSub => '阻止修改密码';

  @override
  String get adminUsersPermissions => '权限';

  @override
  String get adminUsersPermDownload => '下载';

  @override
  String get adminUsersPermUpdate => '更新';

  @override
  String get adminUsersPermUpdateSub => '编辑元数据和媒体库项目';

  @override
  String get adminUsersPermDelete => '删除';

  @override
  String get adminUsersPermUpload => '上传';

  @override
  String get adminUsersPermExplicit => '敏感内容';

  @override
  String get adminUsersLibraryAccess => '媒体库访问权限';

  @override
  String get adminUsersAccessAllLibraries => '访问所有媒体库';

  @override
  String get adminUsersCreateUser => '创建用户';

  @override
  String get adminUsersSaveChanges => '保存更改';

  @override
  String get adminUsersUsernameRequired => '必须填写用户名';

  @override
  String get adminUsersPasswordRequired => '必须填写密码';

  @override
  String get adminUsersUserCreated => '用户已创建';

  @override
  String get adminUsersUserUpdated => '用户已更新';

  @override
  String get adminUsersFailedCreate => '无法创建用户';

  @override
  String get adminUsersFailedUpdate => '无法更新用户';

  @override
  String get adminUsersThisUser => '此用户';

  @override
  String get adminUsersDeleteUserTitle => '删除用户？';

  @override
  String adminUsersDeleteUserContent(String name) {
    return '永久删除 $name？';
  }

  @override
  String adminUsersUserDeleted(String name) {
    return '已删除 $name';
  }

  @override
  String get adminUsersFailedDelete => '无法删除用户';

  @override
  String get adminUsersUnlinkOpenId => '解除 OpenID 绑定';

  @override
  String get adminUsersUnlinkOpenIdTitle => '解除 OpenID 绑定？';

  @override
  String adminUsersUnlinkOpenIdContent(String name) {
    return '移除 $name 的 OpenID 连接？他们需要再次使用 OpenID 登录才能重新绑定。';
  }

  @override
  String get adminUsersOpenIdUnlinked => 'OpenID 已解除绑定';

  @override
  String get adminUsersFailedUnlinkOpenId => '无法解除 OpenID 绑定';

  @override
  String adminUsersByAuthor(String author) {
    return '作者 $author';
  }

  @override
  String get adminUsersListened => '已收听';

  @override
  String get adminUsersStartedAtPosition => '开始位置';

  @override
  String get adminUsersEndedAtPosition => '结束位置';

  @override
  String get adminUsersTotalDuration => '总时长';

  @override
  String get adminUsersStarted => '开始';

  @override
  String get adminUsersUpdated => '更新';

  @override
  String get adminUsersClient => '客户端';

  @override
  String get adminUsersDevice => '设备';

  @override
  String get adminUsersOs => '系统';

  @override
  String get adminUsersPlayMethod => '播放方式';

  @override
  String get adminUsersPlayDirect => '直接播放';

  @override
  String get adminUsersPlayDirectStream => '直接流式播放';

  @override
  String get adminUsersPlayTranscode => '转码';

  @override
  String get adminUsersPlayLocal => '本地';

  @override
  String get adminPodcastsCheckNewEpisodesTitle => '检查新单集';

  @override
  String get adminPodcastsCheckNewEpisodesContent =>
      '这将检查所有播客的 RSS 订阅源，并下载找到的任何新单集（如果已启用自动下载）。';

  @override
  String get adminPodcastsCheckNewEpisodesSubtitle => '扫描 RSS 订阅源并下载新单集';

  @override
  String get adminPodcastsCheck => '检查';

  @override
  String get adminPodcastsCheckingForNew => '正在检查新单集…';

  @override
  String get adminPodcastsCheckingForNewDots => '正在检查新单集...';

  @override
  String get adminPodcastsFailedCheckEpisodes => '检查单集失败';

  @override
  String get adminPodcastsCheckFeedsTooltip => '检查订阅源中是否有新单集';

  @override
  String get adminPodcastsNoPodcastsYet => '还没有播客';

  @override
  String get adminPodcastsTapPlusHint => '点击 + 搜索并添加节目';

  @override
  String adminPodcastsEpisodesCount(int count) {
    return '$count 个单集';
  }

  @override
  String get adminPodcastsAddPodcast => '添加播客';

  @override
  String get adminPodcastsCouldNotFindFeed => '找不到播客订阅源';

  @override
  String get adminPodcastsSearchHint => '搜索播客…';

  @override
  String get adminPodcastsSearchItunesHint => '在 iTunes 中搜索...';

  @override
  String adminPodcastsSearchItunesFor(String query) {
    return '在 iTunes 中搜索「$query」';
  }

  @override
  String get adminPodcastsNoPodcastsFound => '未找到播客';

  @override
  String get adminPodcastsRelToday => '今天';

  @override
  String adminPodcastsWeeksAgo(int count) {
    return '$count 周前';
  }

  @override
  String adminPodcastsMonthsAgo(int count) {
    return '$count 个月前';
  }

  @override
  String adminPodcastsYearsAgo(int count) {
    return '$count 年前';
  }

  @override
  String adminPodcastsUpdated(String when) {
    return '更新于 $when';
  }

  @override
  String get adminPodcastsGenreAll => '全部';

  @override
  String get adminPodcastsGenreTrending => '热门';

  @override
  String get adminPodcastsGenreArts => '艺术';

  @override
  String get adminPodcastsGenreComedy => '喜剧';

  @override
  String get adminPodcastsGenreEducation => '教育';

  @override
  String get adminPodcastsGenreTvFilm => '影视';

  @override
  String get adminPodcastsGenreMusic => '音乐';

  @override
  String get adminPodcastsGenreNews => '新闻';

  @override
  String get adminPodcastsGenreReligion => '宗教';

  @override
  String get adminPodcastsGenreScience => '科学';

  @override
  String get adminPodcastsGenreSports => '体育';

  @override
  String get adminPodcastsGenreTechnology => '科技';

  @override
  String get adminPodcastsGenreBusiness => '商业';

  @override
  String get adminPodcastsGenreFiction => '小说';

  @override
  String get adminPodcastsGenreSocietyCulture => '社会与文化';

  @override
  String get adminPodcastsGenreHealthFitness => '健康与健身';

  @override
  String get adminPodcastsGenreTrueCrime => '真实犯罪';

  @override
  String get adminPodcastsGenreHistory => '历史';

  @override
  String get adminPodcastsGenreKidsFamily => '儿童与家庭';

  @override
  String get adminPodcastsPodcastFallback => '播客';

  @override
  String get adminPodcastsEpisodeFallback => '单集';

  @override
  String get adminPodcastsNoFeedFound => '未找到订阅源 URL';

  @override
  String get adminPodcastsNoFeedAvailable => '没有可用的订阅源 URL';

  @override
  String adminPodcastsAddedToLibrary(String title) {
    return '「$title」已添加到媒体库';
  }

  @override
  String adminPodcastsFailedToAdd(String title) {
    return '无法添加 $title';
  }

  @override
  String adminPodcastsEpisodesInFeed(int count) {
    return '订阅源中共有 $count 个单集';
  }

  @override
  String adminPodcastsMoreEpisodes(int count) {
    return '+ $count 个更多单集';
  }

  @override
  String get adminPodcastsAdding => '正在添加…';

  @override
  String get adminPodcastsAddToLibrary => '添加到媒体库';

  @override
  String get adminPodcastsRemoveShowTitle => '移除节目？';

  @override
  String adminPodcastsRemoveShowContent(String title) {
    return '从服务器中移除「$title」及其所有单集？此操作无法撤销。';
  }

  @override
  String adminPodcastsRemovedShow(String title) {
    return '已移除「$title」';
  }

  @override
  String get adminPodcastsFailedRemoveShow => '无法移除节目';

  @override
  String get adminPodcastsRemoveShowTooltip => '移除节目';

  @override
  String get adminPodcastsSelectMultipleTooltip => '多选';

  @override
  String adminPodcastsDownloadedCount(int count) {
    return '已下载 $count 个';
  }

  @override
  String get adminPodcastsTabDownloaded => '已下载';

  @override
  String get adminPodcastsTabFeed => '订阅源';

  @override
  String get adminPodcastsTabSettings => '设置';

  @override
  String adminPodcastsDownloadingEpisode(String title) {
    return '正在下载「$title」';
  }

  @override
  String get adminPodcastsFailedDownload => '下载失败';

  @override
  String get adminPodcastsDeleteEpisodeTitle => '删除单集？';

  @override
  String adminPodcastsDeleteEpisodeContent(String title) {
    return '删除「$title」？';
  }

  @override
  String get adminPodcastsDeleted => '已删除';

  @override
  String get adminPodcastsFailed => '失败';

  @override
  String get adminPodcastsDeleteEpisodesTitle => '删除单集？';

  @override
  String adminPodcastsDeleteEpisodesContent(int count) {
    return '从服务器中删除 $count 个单集？';
  }

  @override
  String adminPodcastsDeletedEpisodes(int count) {
    return '已删除 $count 个单集';
  }

  @override
  String get adminPodcastsBrowseFeedToDownload => '浏览订阅源以下载';

  @override
  String get adminPodcastsDownloadingDots => '正在下载...';

  @override
  String adminPodcastsDeleteEpisodesCount(int count) {
    return '删除 $count 个单集';
  }

  @override
  String adminPodcastsDownloadingCount(int count) {
    return '正在下载 $count 个单集';
  }

  @override
  String adminPodcastsDownloadEpisodesCount(int count) {
    return '下载 $count 个单集';
  }

  @override
  String get adminPodcastsLookForEpisodesAfter => '查找此日期之后的单集';

  @override
  String get adminPodcastsSelectDate => '选择日期';

  @override
  String get adminPodcastsMaxEpisodes => '最大下载单集数';

  @override
  String adminPodcastsNoNewEpisodesAfter(String date) {
    return '$date 之后没有找到新单集';
  }

  @override
  String adminPodcastsFoundNewEpisodes(int count) {
    return '找到 $count 个新单集 - 正在下载';
  }

  @override
  String get adminPodcastsFailedToCheckNew => '检查新单集失败';

  @override
  String get adminPodcastsCheckAndDownload => '检查并下载';

  @override
  String get adminPodcastsMatchPodcast => '匹配播客';

  @override
  String get adminPodcastsMatchPodcastSubtitle => '在 iTunes 中搜索以更新封面和元数据';

  @override
  String get adminPodcastsAutoDownloadNewEpisodes => '自动下载新单集';

  @override
  String get adminPodcastsAutoDownloadOnSubtitle => '服务器自动下载新单集';

  @override
  String get adminPodcastsAutoDownloadOffSubtitle => '新单集不会自动下载';

  @override
  String get adminPodcastsFailedAutoDownloadUpdate => '无法更新自动下载设置';

  @override
  String get adminPodcastsMaxEpisodesToKeep => '保留的最大单集数';

  @override
  String get adminPodcastsMaxEpisodesToKeepHelp =>
      '0 表示保留所有单集。当自动下载新单集后，如果节目超过此上限，Audiobookshelf 会移除最旧的单集。';

  @override
  String get adminPodcastsNoEpisodeLimit => '无限制';

  @override
  String get adminPodcastsEpisodeLimitInvalid => '请输入 0 或一个整数';

  @override
  String get adminPodcastsCheckSchedule => '检查计划';

  @override
  String get adminPodcastsFrequency => '频率';

  @override
  String get adminPodcastsFreqHourly => '每小时';

  @override
  String get adminPodcastsFreqDaily => '每天';

  @override
  String get adminPodcastsFreqWeekly => '每周';

  @override
  String get adminPodcastsDay => '日期';

  @override
  String get adminPodcastsTime => '时间';

  @override
  String get adminPodcastsDaySun => '周日';

  @override
  String get adminPodcastsDayMon => '周一';

  @override
  String get adminPodcastsDayTue => '周二';

  @override
  String get adminPodcastsDayWed => '周三';

  @override
  String get adminPodcastsDayThu => '周四';

  @override
  String get adminPodcastsDayFri => '周五';

  @override
  String get adminPodcastsDaySat => '周六';

  @override
  String get adminPodcastsFeedUrl => '订阅源 URL';

  @override
  String get adminPodcastsBack => '返回';

  @override
  String get adminPodcastsRootOnly => '仅 Root 用户';

  @override
  String get adminPodcastsDeleting => '正在删除...';

  @override
  String get adminPodcastsDeleteEpisode => '删除单集';

  @override
  String adminPodcastsSeasonChip(String season) {
    return '第 $season 季';
  }

  @override
  String adminPodcastsEpChip(String number) {
    return '第 $number 集';
  }

  @override
  String get adminPodcastsApplyingMatch => '正在应用匹配...';

  @override
  String get adminPodcastsNoResults => '无结果';

  @override
  String get adminPodcastsPodcastMatched => '播客已匹配并更新';

  @override
  String get adminPodcastsFailedMatch => '匹配播客失败';

  @override
  String get adminPodcastsSelectAll => '全选';

  @override
  String get adminPodcastsSelectAllNew => '仅新的';

  @override
  String get adminPodcastsSortNewestFirst => '最新的在前';

  @override
  String get adminPodcastsSortOldestFirst => '最旧的在前';

  @override
  String get adminPodcastsEditInfo => '编辑信息';

  @override
  String get adminPodcastsEditInfoSubtitle => '修改标题、描述、封面等';

  @override
  String get adminPodcastsEditTitle => '编辑播客';

  @override
  String get adminPodcastsReleaseDate => '发布日期';

  @override
  String get adminPodcastsExplicit => '敏感内容';

  @override
  String get adminPodcastsExplicitSubtitle => '将此播客标记为敏感内容';

  @override
  String get episodeListEpisodeFallback => '单集';

  @override
  String get episodeListUnknownPodcast => '未知播客';

  @override
  String episodeListMarkedFinished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个单集已标记为完成',
      one: '1 个单集已标记为完成',
    );
    return '$_temp0';
  }

  @override
  String episodeListMarkedUnfinished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个单集已标记为未完成',
      one: '1 个单集已标记为未完成',
    );
    return '$_temp0';
  }

  @override
  String get episodeListUnsubscribeFromNewEpisodes => '取消订阅新单集';

  @override
  String get episodeListSubscribeToNewEpisodes => '订阅新单集';

  @override
  String get episodeListSubscribeTitle => '订阅此播客？';

  @override
  String get episodeListSubscribeContent => '当服务器上出现新单集时，它们将被自动下载并添加到您的收听队列中。';

  @override
  String get episodeListSubscribe => '订阅';

  @override
  String get episodeListShowFinishedEpisodes => '显示已完成的单集';

  @override
  String get episodeListHideFinishedEpisodes => '隐藏已完成的单集';

  @override
  String get episodeListHideFinished => '隐藏已完成';

  @override
  String get episodeListShowSettings => '显示设置';

  @override
  String get episodeListPlaysNewerToOlder => '从新到旧播放';

  @override
  String get episodeListPlaysOlderToNewer => '从旧到新播放';

  @override
  String episodeListEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个单集',
      one: '1 个单集',
    );
    return '$_temp0';
  }

  @override
  String episodeListUnfinishedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个未完成',
      one: '1 个未完成',
    );
    return '$_temp0';
  }

  @override
  String get episodeListAutoDownloadChip => '自动下载';

  @override
  String get episodeListSubscribedChip => '已订阅';

  @override
  String get episodeListExplicitChip => '敏感';

  @override
  String get episodeListSortNewest => '最新';

  @override
  String get episodeListSortOldest => '最旧';

  @override
  String get episodeListSortBy => '单集排序';

  @override
  String get episodeListSortPubDate => '发布日期';

  @override
  String get episodeListSortTitle => '标题';

  @override
  String get episodeListSortSeason => '季';

  @override
  String get episodeListSortEpisode => '单集编号';

  @override
  String get episodeListSortFileName => '文件名';

  @override
  String get episodeListSortReverseHint => '再次点击可反转顺序';

  @override
  String episodeListAddedToAbsorbing(String title) {
    return '已将「$title」添加到收听中';
  }

  @override
  String get episodeDetailEpisodeFallback => '单集';

  @override
  String get episodeDetailMarkedNotFinished => '已标记为未完成';

  @override
  String get episodeDetailMarkedFinishedNice => '已标记为完成 - 干得漂亮！';

  @override
  String get episodeDetailMarkAbsorbedContent => '这会将此单集的进度设置为 100%。';

  @override
  String get episodeDetailResetProgressContent =>
      '这将清除此单集的所有进度并将其重置到开头。此操作无法撤销。';

  @override
  String get episodeDetailToday => '今天';

  @override
  String get episodeDetailYesterday => '昨天';

  @override
  String episodeDetailDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String episodeDetailWeeksAgo(int count) {
    return '$count 周前';
  }

  @override
  String episodeDetailDurationHm(int hours, int minutes) {
    return '$hours 小时 $minutes 分';
  }

  @override
  String episodeDetailDurationM(int minutes) {
    return '$minutes 分';
  }

  @override
  String get episodeDetailResume => '继续播放';

  @override
  String get episodeDetailPlayEpisode => '播放单集';

  @override
  String episodeDetailEpisodeNumber(String number) {
    return '第 $number 集';
  }

  @override
  String episodeDetailSeasonNumber(String number) {
    return '第 $number 季';
  }

  @override
  String get editMetadataUpdatedFromMatch => '已根据匹配更新元数据';

  @override
  String editMetadataConfirmMatch(String title) {
    return '这将使用以下内容更新此书的服务器元数据:\n\n「$title」\n\n服务器上的所有字段和封面都将被覆盖。';
  }

  @override
  String editMetadataConfirmMatchWithAuthor(String title, String author) {
    return '这将使用以下内容更新此书的服务器元数据:\n\n「$title」（作者 $author）\n\n服务器上的所有字段和封面都将被覆盖。';
  }

  @override
  String get seriesBooksFindMissingTitle => '扫描缺失书籍';

  @override
  String get seriesBooksFindMissingContent =>
      '此功能将检索 Audible以查找该系列中你的媒体库可能缺失的书籍。\n\n系统会优先通过 ASIN 进行匹配（取决于你的服务器中书籍是否包含 ASIN），若无则通过书名进行匹配。搜索结果可能不会完全准确。';

  @override
  String get seriesBooksCouldNotFindOnAudible => '在 Audible 上找不到此系列';

  @override
  String seriesBooksMarkAllNotFinishedContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这将清除该系列中全部 $count 本书的完成状态。',
      one: '这将清除该系列中 1 本书的完成状态。',
    );
    return '$_temp0';
  }

  @override
  String seriesBooksFullyAbsorbContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这将把该系列中的全部 $count 本书标记为已完成。',
      one: '这将把该系列中的 1 本书标记为已完成。',
    );
    return '$_temp0';
  }

  @override
  String get seriesBooksUnmarkAll => '全部取消标记';

  @override
  String get seriesBooksShowAllBooks => '显示所有书籍';

  @override
  String get seriesBooksGroupBySubSeries => '按子系列分组';

  @override
  String get seriesBooksLoadingSubSeries => '正在加载子系列...';

  @override
  String seriesBooksBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get seriesBooksDone => '完成';

  @override
  String get seriesBooksExplicitBadge => 'E';

  @override
  String get expandedCardStreaming => '串流播放';

  @override
  String get expandedCardDeviceFallback => '设备';

  @override
  String bookmarksScreenPositionInBook(String position, String bookTitle) {
    return '$position（在《$bookTitle》中）';
  }

  @override
  String get bookmarksScreenClose => '关闭';

  @override
  String get bookmarksScreenSortNewest => '最新';

  @override
  String get bookmarksScreenSortPosition => '位置';

  @override
  String statsScreenStreakDays(int count) {
    return '$count 天';
  }

  @override
  String statsScreenSessionCountOne(int count) {
    return '$count 个会话';
  }

  @override
  String statsScreenSessionCountOther(int count) {
    return '$count 个会话';
  }

  @override
  String get statsScreenDayMon => '周一';

  @override
  String get statsScreenDayTue => '周二';

  @override
  String get statsScreenDayWed => '周三';

  @override
  String get statsScreenDayThu => '周四';

  @override
  String get statsScreenDayFri => '周五';

  @override
  String get statsScreenDaySat => '周六';

  @override
  String get statsScreenDaySun => '周日';

  @override
  String statsScreenDurationHm(int h, int m) {
    return '$h 小时 $m 分';
  }

  @override
  String statsScreenDurationM(int m) {
    return '$m 分';
  }

  @override
  String get statsScreenDurationLessThanMin => '不足 1 分钟';

  @override
  String get statsScreenDurationZero => '0 分钟';

  @override
  String statsScreenDurationShortH(int h) {
    return '$h 小时';
  }

  @override
  String statsScreenDurationShortM(int m) {
    return '$m 分';
  }

  @override
  String get statsScreenCouldNotLoadItem => '无法加载项目';

  @override
  String get statsScreenCouldNotFindEpisode => '找不到单集';

  @override
  String statsScreenByAuthor(String author) {
    return '作者 $author';
  }

  @override
  String get statsScreenListened => '已收听';

  @override
  String get sessionEditTitle => '编辑会话';

  @override
  String get sessionDayLabel => '日期';

  @override
  String get sessionEndPosition => '结束位置';

  @override
  String get sessionEndPositionHint => '修改此项可能会同时更新您当前的进度。';

  @override
  String get statsViewSessions => '查看会话';

  @override
  String statsSessionsForDate(String date) {
    return '$date 的会话';
  }

  @override
  String get statsNoSessionsForDate => '这一天没有找到收听会话';

  @override
  String get statsSearchSessions => '搜索会话';

  @override
  String get statsNoSessionSearchResults => '没有会话符合您的搜索条件';

  @override
  String get statsSessionsLoadFailed => '无法加载这一天的会话';

  @override
  String get sessionDeleteConfirmTitle => '删除会话？';

  @override
  String get sessionDeleteConfirmBody => '这将移除该会话，并按相应时长减少您的收听总计。此操作无法撤销。';

  @override
  String get sessionSaved => '会话已更新';

  @override
  String get sessionDeleted => '会话已删除';

  @override
  String get sessionSaveFailed => '无法保存更改';

  @override
  String get sessionDeleteFailed => '无法删除此会话';

  @override
  String get statsScreenStartedAtPosition => '开始位置';

  @override
  String get statsScreenEndedAtPosition => '结束位置';

  @override
  String get statsScreenTotalDuration => '总时长';

  @override
  String get statsScreenStarted => '开始';

  @override
  String get statsScreenUpdated => '更新';

  @override
  String get statsScreenClient => '客户端';

  @override
  String get statsScreenDevice => '设备';

  @override
  String get statsScreenOs => '系统';

  @override
  String get statsScreenPlayMethod => '播放方式';

  @override
  String get statsScreenLoading => '加载中...';

  @override
  String get statsScreenJumpToStart => '跳到开头';

  @override
  String get statsScreenJumpToEnd => '跳到结尾';

  @override
  String get statsScreenPlayMethodDirect => '直接播放';

  @override
  String get statsScreenPlayMethodDirectStream => '直接流式播放';

  @override
  String get statsScreenPlayMethodTranscode => '转码';

  @override
  String get statsScreenPlayMethodLocal => '本地';

  @override
  String get statsScreenAmLabel => '上午';

  @override
  String get statsScreenPmLabel => '下午';

  @override
  String statsScreenDateAtTime(
    String month,
    int day,
    int year,
    int hour,
    String minute,
    String ampm,
  ) {
    return '$year年$month月$day日 $hour:$minute $ampm';
  }

  @override
  String statsShortDate(String month, int day, int year) {
    return '$year年$month月$day日';
  }

  @override
  String get statsScreenMonthJan => '1月';

  @override
  String get statsScreenMonthFeb => '2月';

  @override
  String get statsScreenMonthMar => '3月';

  @override
  String get statsScreenMonthApr => '4月';

  @override
  String get statsScreenMonthMay => '5月';

  @override
  String get statsScreenMonthJun => '6月';

  @override
  String get statsScreenMonthJul => '7月';

  @override
  String get statsScreenMonthAug => '8月';

  @override
  String get statsScreenMonthSep => '9月';

  @override
  String get statsScreenMonthOct => '10月';

  @override
  String get statsScreenMonthNov => '11月';

  @override
  String get statsScreenMonthDec => '12月';

  @override
  String get upcomingReleasesTitle => '即将上架';

  @override
  String get upcomingReleasesRescanTitle => '重新扫描？';

  @override
  String upcomingReleasesRescanContent(int days) {
    return '这些结果是 $days 天前获取的。发布日期可能已发生变更——是否需要重新扫描？';
  }

  @override
  String get upcomingReleasesNotNow => '稍后再说';

  @override
  String get upcomingReleasesRescan => '重新扫描';

  @override
  String get upcomingReleasesRescanReleaseDate => '重新扫描发布日期';

  @override
  String get upcomingReleasesRescanning => '正在重新扫描...';

  @override
  String upcomingReleasesUpdatedWithDate(String date) {
    return '更新于 $date';
  }

  @override
  String get upcomingReleasesNoReleaseDateFound => '未找到发布日期';

  @override
  String get upcomingReleasesRescanFailed => '重新扫描失败';

  @override
  String get upcomingReleasesRemoveFromList => '从列表中移除';

  @override
  String get upcomingReleasesRemovedFromList => '已从列表中移除';

  @override
  String get upcomingReleasesDateChip => '发布日期';

  @override
  String upcomingReleasesCheckingSeries(String name, int processed, int total) {
    return '正在获取 $name... ($processed/$total)';
  }

  @override
  String get upcomingReleasesLoadingSeries => '系列加载中...';

  @override
  String get upcomingReleasesScannedToday => '(今天已扫描)';

  @override
  String get upcomingReleasesScannedYesterday => '(昨天已扫描)';

  @override
  String upcomingReleasesScannedDaysAgo(int days) {
    return '(扫描于 $days 天前)';
  }

  @override
  String upcomingReleasesUpcomingCount(int count) {
    return '$count 个即将发布';
  }

  @override
  String upcomingReleasesRecentCount(int count) {
    return '$count 个最近更新';
  }

  @override
  String get upcomingReleasesNoneFound => '未找到即将推出或最近更新的内容';

  @override
  String upcomingReleasesAcrossSeries(String summary, int count) {
    return '$summary共 $count 个系列';
  }

  @override
  String upcomingReleasesCheckedSeries(int count) {
    return '已扫描 Audible 上的 $count 个系列';
  }

  @override
  String upcomingReleasesDateFormat(String month, int day, int year) {
    return '$year-$month-$day';
  }

  @override
  String upcomingReleasesSequenceLabel(String sequence) {
    return '#$sequence';
  }

  @override
  String get upcomingReleasesBadgeUpcoming => '即将发布';

  @override
  String get upcomingReleasesBadgeAdded => '已添加';

  @override
  String get upcomingReleasesBadgeMissing => '缺失';

  @override
  String get upcomingReleasesScanSettingsTitle => '扫描设置';

  @override
  String get upcomingReleasesFinishedAfterTitle => '多长时间未出新作即视为系列完结';

  @override
  String get upcomingReleasesFinishedAfterDesc =>
      '最后一本书早于该时间的系列会在扫描时跳过，仅每一两个月重新检查一次。';

  @override
  String upcomingReleasesFinishedAfterYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 年',
      one: '1 年',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesFinishedAfterNever => '永不';

  @override
  String get upcomingReleasesSkippedTitle => '跳过的系列';

  @override
  String get upcomingReleasesSkippedNone => '尚未跳过任何内容';

  @override
  String upcomingReleasesSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '跳过 $count 个',
      one: '跳过 1 个',
    );
    return '$_temp0';
  }

  @override
  String upcomingReleasesSkippedLastBook(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '最后一本书在 $count 年前',
      one: '最后一本书在 1 年前',
      zero: '最后一本书不足一年',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesSkippedUnmatched => '无法在 Audible 上匹配此系列';

  @override
  String get upcomingReleasesSkippedScanNow => '立即扫描';

  @override
  String get upcomingReleasesSkippedAlwaysScan => '始终扫描';

  @override
  String get upcomingReleasesSkippedNeverScan => '永不扫描';

  @override
  String upcomingReleasesSkippedScanFound(String name) {
    return '在 $name 中发现了新发布';
  }

  @override
  String upcomingReleasesSkippedScanNone(String name) {
    return '$name 中没有新内容';
  }

  @override
  String get upcomingReleasesSkippedOtherLibrary => '此列表来自另一个媒体库。运行重新扫描以刷新它。';

  @override
  String get upcomingReleasesChipUpcoming => '即将发布';

  @override
  String upcomingReleasesChipMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '缺失 $count 个',
      one: '缺失 1 个',
      zero: '缺失',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesNoMissing => '未发现缺失书籍';

  @override
  String get upcomingReleasesScanSeries => '扫描系列';

  @override
  String get upcomingReleasesScanUpcomingOption => '即将发布';

  @override
  String get upcomingReleasesScanUpcomingOptionDesc => '快速扫描新书和即将上架的书';

  @override
  String get upcomingReleasesScanDeepOption => '深度扫描';

  @override
  String get upcomingReleasesScanDeepOptionDesc => '同时查找每个系列中缺失的书籍 - 耗时更长';

  @override
  String get upcomingReleasesFirstScanNote =>
      '首次扫描会检查 Audible 上的每个系列，可能需要几分钟。系列整理完成后，后续扫描会快得多。';

  @override
  String get upcomingReleasesLastScanReport => '上次扫描报告';

  @override
  String upcomingReleasesReportChecked(int count) {
    return '已在 Audible 上检查: $count';
  }

  @override
  String upcomingReleasesReportSkipped(int count) {
    return '已跳过: $count';
  }

  @override
  String upcomingReleasesReportUnmatched(int count) {
    return '无法在 Audible 上匹配: $count';
  }

  @override
  String upcomingReleasesReportFailed(int count) {
    return '检查失败: $count';
  }

  @override
  String upcomingReleasesReportFound(int upcoming, int recent) {
    return '发现 $upcoming 个即将发布，$recent 个近期发布';
  }

  @override
  String upcomingReleasesReportFoundDeep(
    int upcoming,
    int recent,
    int missing,
  ) {
    return '发现 $upcoming 个即将发布，$recent 个近期发布，$missing 个缺失';
  }

  @override
  String upcomingReleasesReportMore(int count) {
    return '+$count 更多';
  }

  @override
  String get upcomingReleasesBadgeNew => '新';

  @override
  String get upcomingReleasesOpenSeries => '在 Audible 上打开系列';

  @override
  String get upcomingReleasesOpenLibrarySeries => '在媒体库中打开系列';

  @override
  String get upcomingReleasesAsinCopied => '系列 ASIN 已复制';

  @override
  String get upcomingReleasesSetSeriesAsin => '设置系列 ASIN';

  @override
  String get upcomingReleasesSetAsinInstructions =>
      '在 audible.com 上找到该系列并复制页面链接 - ASIN 是以 B0 开头的 10 位代码（如 B08S2YN3YS）。粘贴完整链接也可以。';

  @override
  String get upcomingReleasesSetAsinHint => 'B0… 或 audible.com 链接';

  @override
  String get upcomingReleasesSetAsinSave => '保存';

  @override
  String get upcomingReleasesSetAsinInvalid => '该文本中未找到 ASIN';

  @override
  String get upcomingReleasesSetAsinSaved => '系列已关联 - 正在扫描';

  @override
  String upcomingReleasesRemoveTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '移除 $count 本书',
      one: '移除书籍',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesRemoveThisScan => '从本次扫描中移除';

  @override
  String get upcomingReleasesRemoveThisScanDesc => '可能在未来扫描中重新出现';

  @override
  String get upcomingReleasesRemoveForever => '从本次及未来的扫描中移除';

  @override
  String get upcomingReleasesRemoveForeverDesc => '将移至已移除列表，可随时恢复';

  @override
  String get upcomingReleasesRemovedForeverToast => '已移除 - 不会在未来的扫描中显示';

  @override
  String get upcomingReleasesRemovedBooksTitle => '已移除的书籍';

  @override
  String upcomingReleasesRemovedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesRemovedNone => '没有被移除的书籍';

  @override
  String get upcomingReleasesRestore => '恢复';

  @override
  String get upcomingReleasesRestoredToast => '已恢复';

  @override
  String get upcomingReleasesRestoredNextScan => '已恢复 - 将在下次扫描后显示';

  @override
  String upcomingReleasesSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已选择 $count 个',
      one: '已选择 1 个',
    );
    return '$_temp0';
  }

  @override
  String get upcomingReleasesBulkRequest => '请求';

  @override
  String get upcomingReleasesBulkRemove => '移除';

  @override
  String upcomingReleasesBulkRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已移除 $count 个',
      one: '已移除 1 个',
    );
    return '$_temp0';
  }

  @override
  String upcomingReleasesBulkRequestDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已发送 $count 个请求',
      one: '已发送 1 个请求',
    );
    return '$_temp0';
  }

  @override
  String upcomingReleasesBulkRequestSkipped(int count) {
    return '已跳过 $count 个';
  }

  @override
  String upcomingReleasesBulkScanned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已重新扫描 $count 个系列',
      one: '已重新扫描 1 个系列',
    );
    return '$_temp0';
  }

  @override
  String upcomingReleasesBulkScanFound(int count) {
    return '$count 个有新书';
  }

  @override
  String get seriesExcludeFromScan => '从系列扫描中排除';

  @override
  String get seriesIncludeInScan => '纳入系列扫描';

  @override
  String get homeScreenEpisodeFallback => '单集';

  @override
  String get libraryScreenUnknownTitle => '未知标题';

  @override
  String get playlistDetailDefaultName => '播放列表';

  @override
  String playlistDetailItemCount(int count) {
    return '$count 个项目';
  }

  @override
  String get playlistDetailUnfinished => '未完成';

  @override
  String get playlistDetailRemoveFromPlaylist => '从播放列表中移除';

  @override
  String get playlistDetailDone => '完成';

  @override
  String playlistDetailItemsMarkedFinished(int count) {
    return '已标记 $count 个项目为完成';
  }

  @override
  String playlistDetailItemsMarkedUnfinished(int count) {
    return '已标记 $count 个项目为未完成';
  }

  @override
  String playlistDetailItemsRemoved(int count) {
    return '已移除 $count 个项目';
  }

  @override
  String playlistDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到收听中';
  }

  @override
  String get collectionDetailDefaultName => '收藏集';

  @override
  String smartScopeBookCount(int count) {
    return '智能范围 · $count 本图书';
  }

  @override
  String get smartScopeNew => '新建智能范围';

  @override
  String get smartScopeNewSubtitle => '将一组筛选条件保存为会自动更新的列表';

  @override
  String get smartScopeEditTitle => '编辑智能范围';

  @override
  String get smartScopeIcon => '图标';

  @override
  String get smartScopePublic => '对所有用户可见';

  @override
  String get smartScopeKobo => '同步到 Kobo';

  @override
  String get smartScopeRules => '规则';

  @override
  String get smartScopeMatchAll => '匹配全部';

  @override
  String get smartScopeMatchAny => '匹配任意';

  @override
  String get smartScopeAddRule => '添加规则';

  @override
  String get smartScopeAddGroup => '添加分组';

  @override
  String get smartScopeGroup => '分组';

  @override
  String get smartScopeStartFrom => '从以下开始';

  @override
  String get smartScopeFromScratch => '从头创建';

  @override
  String get smartScopeTplHasSeries => '有系列';

  @override
  String get smartScopeTplRecent => '最近添加';

  @override
  String get smartScopeTplPdf => '仅 PDF';

  @override
  String get smartScopeTplNoGenres => '无体裁';

  @override
  String get smartScopeTplEpub => '仅 EPUB';

  @override
  String get smartScopeCounting => '正在统计...';

  @override
  String get smartScopeSort => '默认排序';

  @override
  String get smartScopeAddSort => '添加排序级别';

  @override
  String get smartScopeSortNone => '未设置排序，因此按标题排序。';

  @override
  String get smartScopeAscending => '升序';

  @override
  String get smartScopeDescending => '降序';

  @override
  String get smartScopeDelete => '删除智能范围';

  @override
  String get smartScopeSaveFailed => '无法保存智能范围';

  @override
  String get smartScopeDeleteFailed => '无法删除智能范围';

  @override
  String get smartScopeLoadFailed => '无法加载智能范围';

  @override
  String get smartScopeUnsupportedRule => '此规则只能在 BookOrbit 网页端修改。它将保持不变。';

  @override
  String get smartScopeAnd => '且';

  @override
  String get smartScopeDays => '天';

  @override
  String get smartScopeWeeks => '周';

  @override
  String get smartScopeMonths => '月';

  @override
  String get smartScopePickDate => '选择日期';

  @override
  String get smartScopeAddValue => '添加值';

  @override
  String get smartScopeValue => '值';

  @override
  String get smartScopeCustomFields => '自定义字段';

  @override
  String get smartScopeAnyProvider => '任意提供商';

  @override
  String get smartScopeScoreOutstanding => '极佳';

  @override
  String get smartScopeScoreGood => '良好';

  @override
  String get smartScopeScoreFair => '一般';

  @override
  String get smartScopeScorePoor => '较差';

  @override
  String get smartScopeMb => 'MB';

  @override
  String get smartScopeMaxValues => '最多 20 个值';

  @override
  String get scopeFieldTitle => '标题';

  @override
  String get scopeFieldAuthor => '作者';

  @override
  String get scopeFieldSeries => '系列';

  @override
  String get scopeFieldSeriesIndex => '系列序号';

  @override
  String get scopeFieldGenre => '体裁';

  @override
  String get scopeFieldTag => '标签';

  @override
  String get scopeFieldReadStatus => '阅读状态';

  @override
  String get scopeFieldReadProgress => '阅读进度';

  @override
  String get scopeFieldRating => '你的评分';

  @override
  String get scopeFieldFormat => '格式';

  @override
  String get scopeFieldLibrary => '媒体库';

  @override
  String get scopeFieldCollection => '收藏夹';

  @override
  String get scopeFieldPublisher => '出版社';

  @override
  String get scopeFieldLanguage => '语言';

  @override
  String get scopeFieldPublishedDate => '出版日期';

  @override
  String get scopeFieldPublishedYear => '出版年份';

  @override
  String get scopeFieldAddedAt => '添加日期';

  @override
  String get scopeFieldStartedAt => '开始日期';

  @override
  String get scopeFieldFinishedAt => '完成日期';

  @override
  String get scopeFieldPageCount => '页数';

  @override
  String get scopeFieldFileSize => '文件大小';

  @override
  String get scopeFieldCommunityRating => '社区评分';

  @override
  String get scopeFieldCommunityRatingCount => '社区评论数';

  @override
  String get scopeFieldMetadataScore => '元数据评分';

  @override
  String get scopeFieldIsbn => 'ISBN';

  @override
  String get scopeFieldDescription => '简介';

  @override
  String get scopeFieldCover => '封面';

  @override
  String get scopeFieldAudioCover => '有声书封面';

  @override
  String get scopeFieldFileAvailability => '文件可用性';

  @override
  String get scopeFieldLockStatus => '锁定状态';

  @override
  String get scopeFieldSeriesStatus => '系列状态';

  @override
  String get scopeSortUpdatedAt => '更新日期';

  @override
  String get scopeSortLastReadAt => '最近阅读';

  @override
  String get scopeSortRandom => '随机';

  @override
  String get scopeOpContains => '包含';

  @override
  String get scopeOpNotContains => '不包含';

  @override
  String get scopeOpStartsWith => '开头是';

  @override
  String get scopeOpEndsWith => '结尾是';

  @override
  String get scopeOpEq => '是';

  @override
  String get scopeOpNotEq => '不是';

  @override
  String get scopeOpIsEmpty => '为空';

  @override
  String get scopeOpIsNotEmpty => '不为空';

  @override
  String get scopeOpGt => '大于';

  @override
  String get scopeOpGte => '至少';

  @override
  String get scopeOpLt => '小于';

  @override
  String get scopeOpLte => '至多';

  @override
  String get scopeOpBetween => '介于';

  @override
  String get scopeOpIncludesAny => '包含以下任意';

  @override
  String get scopeOpIncludesAll => '包含以下全部';

  @override
  String get scopeOpExcludesAll => '排除以下全部';

  @override
  String get scopeOpBefore => '早于';

  @override
  String get scopeOpAfter => '晚于';

  @override
  String get scopeOpWithinLast => '在最近';

  @override
  String get scopeOpIsMissing => '缺失';

  @override
  String get scopeOpIsPresent => '存在';

  @override
  String get scopeOpIsUnread => '未读';

  @override
  String get scopeOpIsInProgress => '在读';

  @override
  String get scopeOpIsFinished => '已读完';

  @override
  String get scopeOpIsLocked => '已锁定';

  @override
  String get scopeOpIsUnlocked => '未锁定';

  @override
  String get scopeOpIsUpNext => '是下一本';

  @override
  String get scopeOpIsTrue => '是';

  @override
  String get scopeOpIsFalse => '否';

  @override
  String smartScopeMatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本图书匹配',
      one: '1 本图书匹配',
      zero: '没有匹配的图书',
    );
    return '$_temp0';
  }

  @override
  String smartScopeDeleteConfirm(String name) {
    return '删除「$name」？此操作无法撤销。';
  }

  @override
  String collectionDetailBookCount(int count) {
    return '$count本书';
  }

  @override
  String get collectionDetailDone => '完成';

  @override
  String collectionDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到收听中';
  }

  @override
  String get audibleSeriesNoBooksFound => '未在 Audible 上找到书籍';

  @override
  String get audibleSeriesFailedToLoad => '无法从 Audible 加载系列';

  @override
  String audibleSeriesSummary(int total, int missing) {
    return 'Audible 共 $total 本 · 缺失 $missing';
  }

  @override
  String audibleSeriesSummaryWithUpcoming(
    int total,
    int missing,
    int upcoming,
  ) {
    return 'Audible 共 $total 本 · 缺失 $missing · 即将发布 $upcoming';
  }

  @override
  String audibleSeriesFilterMissing(int count) {
    return '缺失 ($count)';
  }

  @override
  String audibleSeriesFilterUpcoming(int count) {
    return '即将发布 ($count)';
  }

  @override
  String audibleSeriesFilterAll(int count) {
    return '全部 ($count)';
  }

  @override
  String get audibleSeriesSearching => '正在搜索 Audible...';

  @override
  String get audibleSeriesCompleteSeries => '您已拥有完整系列！';

  @override
  String get audibleSeriesNoUpcoming => '未找到即将上架的内容';

  @override
  String get audibleSeriesUpcomingBadge => '即将发布';

  @override
  String get audibleSeriesAbridged => '删节版';

  @override
  String get audibleSeriesRegionTitle => 'Audible 区域';

  @override
  String get audibleSeriesOpenOnAudible => '在 Audible 上打开';

  @override
  String get audibleSeriesAddToCalendar => '添加到日历';

  @override
  String get audibleSeriesAddToUpcoming => '添加到即将上架';

  @override
  String get audibleSeriesAddedToUpcoming => '已添加到即将上架';

  @override
  String get audibleSeriesAlreadyInUpcoming => '已在即将上架页面中';

  @override
  String get audibleSeriesCouldNotOpenAudible => '无法打开 Audible';

  @override
  String get audibleSeriesCouldNotOpenCalendar => '无法打开日历';

  @override
  String audibleSeriesCalendarDescription(String seriesName) {
    return '$seriesName 系列的新有声书发布';
  }

  @override
  String get authorBooksGroupBySeries => '按系列分组';

  @override
  String get authorBooksList => '列表';

  @override
  String get authorBooksGrid => '网格';

  @override
  String authorBooksBookCount(int count) {
    return '$count 本书';
  }

  @override
  String get metadataLookupCover => '封面';

  @override
  String get metadataLookupChooseFields => '选择要应用的字段';

  @override
  String metadataLookupApplyFields(int count) {
    return '应用 $count 个字段';
  }

  @override
  String metadataLookupFieldsSavedLocally(int count) {
    return '$count 个字段已本地保存';
  }

  @override
  String get metadataLookupOverrideLocalDisplay => '覆盖本地显示';

  @override
  String get equalizerPresetFlat => '原声';

  @override
  String get equalizerPresetVoiceBoost => '人声增强';

  @override
  String get equalizerPresetBassBoost => '低音增强';

  @override
  String get equalizerPresetTrebleBoost => '高音增强';

  @override
  String get equalizerPresetPodcast => '播客模式';

  @override
  String get equalizerPresetAudiobook => '有声书';

  @override
  String get equalizerPresetReduceNoise => '降噪模式';

  @override
  String get equalizerPresetLoudness => '响度';

  @override
  String equalizerEditingSavedNamed(String title) {
    return '正在编辑\"$title\"';
  }

  @override
  String get equalizerEditingSavedGeneric => '正在编辑已保存的均衡器';

  @override
  String get equalizerPerBookEq => '每本书单独配置';

  @override
  String get notesDeleteNoteQuestion => '删除笔记？';

  @override
  String notesDeleteNoteContent(String title) {
    return '删除「$title」？';
  }

  @override
  String get notesExport => '导出';

  @override
  String get notesNewNote => '新建笔记';

  @override
  String get librarySortFilterUpcomingReleases => '即将发布';

  @override
  String get librarySortFilterMatchAllAuthorsSubtitle => '从元数据提供商为每位作者获取照片和简介';

  @override
  String get librarySortFilterUpcomingReleasesSubtitle => 'Audible 中检查系列新书';

  @override
  String sleepTimerSheetChaptersLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '剩余 $count 章',
      one: '剩余 1 章',
    );
    return '$_temp0';
  }

  @override
  String sleepTimerSheetAddMinutesChip(int minutes) {
    return '+$minutes 分';
  }

  @override
  String sleepTimerSheetAddChaptersChip(int count) {
    return '+$count 章';
  }

  @override
  String sleepTimerSheetMinShort(int minutes) {
    return '$minutes 分';
  }

  @override
  String sleepTimerHoursOnly(int hours) {
    return '$hours 时';
  }

  @override
  String sleepTimerHoursMinutes(int hours, int minutes) {
    return '$hours 时 $minutes 分';
  }

  @override
  String sleepTimerStartDuration(String duration) {
    return '启动 $duration 定时器';
  }

  @override
  String sleepTimerLastUsed(String duration) {
    return '上次定时 $duration';
  }

  @override
  String get sleepTimerCustom => '自定义';

  @override
  String get sleepTimerWheelHourUnit => '时';

  @override
  String get sleepTimerWheelMinuteUnit => '分';

  @override
  String sleepTimerSheetSecondsShort(int seconds) {
    return '$seconds 秒';
  }

  @override
  String sleepTimerSheetMinSecShort(int minutes, int seconds) {
    return '$minutes 分 $seconds 秒';
  }

  @override
  String sleepTimerSheetChaptersValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 章',
      one: '1 章',
    );
    return '$_temp0';
  }

  @override
  String sleepTimerSheetChaptersChip(int count) {
    return '$count 章';
  }

  @override
  String sleepTimerSheetStartChapterSleep(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '听完 $count 章结束',
      one: '听完 1 章结束',
    );
    return '$_temp0';
  }

  @override
  String get sleepTimerSheetRewindOnSleep => '定时结束自动倒回';

  @override
  String get sleepTimerSheetShake => '摇一摇';

  @override
  String sleepTimerSheetAddsMinutes(int minutes) {
    return '添加 $minutes 分钟';
  }

  @override
  String get sleepTimerSheetAddsOneChapter => '添加 1 章';

  @override
  String get sleepTimerSheetResetsToFull => '重置为完整时长';

  @override
  String get sleepTimerSheetTabSpecificChapter => '章节';

  @override
  String get sleepTimerSheetSpecificNoChapters => '没有可用的章节';

  @override
  String sleepTimerSheetSpecificChapterFallback(int number) {
    return '第 $number 章';
  }

  @override
  String get sleepTimerSheetSpecificPassedShort => '已过';

  @override
  String get sleepTimerSheetSpecificStart => '章节开始';

  @override
  String get sleepTimerSheetSpecificEnd => '章节结束';

  @override
  String get sleepTimerSheetSpecificEndsAt => '睡眠定时器将于';

  @override
  String sleepTimerSheetSpecificCountdown(String countdown) {
    return '$countdown 后';
  }

  @override
  String get sleepTimerSheetSpecificAlreadyPassed => '此时间点已过';

  @override
  String get sleepTimerSheetSpecificStartButton => '启动定时器';

  @override
  String get sleepTimerSheetSpecificStartButtonPassed => '已过';

  @override
  String get timeAm => '上午';

  @override
  String get timePm => '下午';

  @override
  String get timePeriodDawn => '凌晨';

  @override
  String get timePeriodMorningEarly => '早上';

  @override
  String get timePeriodMorning => '上午';

  @override
  String get timePeriodNoon => '中午';

  @override
  String get timePeriodAfternoon => '下午';

  @override
  String get timePeriodDusk => '傍晚';

  @override
  String get timePeriodNight => '晚上';

  @override
  String get timePeriodLateNight => '深夜';

  @override
  String get collectionPickerCollectionFallback => '收藏集';

  @override
  String collectionPickerNameWithCount(String name, int count) {
    return '$name ($count)';
  }

  @override
  String get playlistPickerPlaylistFallback => '播放列表';

  @override
  String playlistPickerNameWithCount(String name, int count) {
    return '$name ($count)';
  }

  @override
  String get cardChaptersPlayFromChapterTitle => '从该章节开始播放？';

  @override
  String cardChaptersPlayFromChapterContent(String title) {
    return '从「$title」开始播放？';
  }

  @override
  String get cardChaptersPlay => '播放';

  @override
  String get absorbingSharedToday => '今天';

  @override
  String get absorbingSharedYesterday => '昨天';

  @override
  String get absorbingSharedMonday => '星期一';

  @override
  String get absorbingSharedTuesday => '星期二';

  @override
  String get absorbingSharedWednesday => '星期三';

  @override
  String get absorbingSharedThursday => '星期四';

  @override
  String get absorbingSharedFriday => '星期五';

  @override
  String get absorbingSharedSaturday => '星期六';

  @override
  String get absorbingSharedSunday => '星期日';

  @override
  String get absorbingSharedAm => '上午';

  @override
  String get absorbingSharedPm => '下午';

  @override
  String sectionDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到收听中';
  }

  @override
  String get sectionDetailDoneBadge => '完成';

  @override
  String get homeCustomizeAddGenreTitle => '新增类型分区';

  @override
  String get homeCustomizeAddGenreSubtitle => '选择一个类型显示在你的首页';

  @override
  String get homeSectionDoneBadge => '完成';

  @override
  String get tipsSheetQuickBookmarksTitle => '快速书签';

  @override
  String get tipsSheetQuickBookmarksDesc => '长按任意卡片上的书签按钮即可立即添加书签，无需打开书签页面。';

  @override
  String get tipsSheetCoverPlayPauseTitle => '点击封面播放/暂停';

  @override
  String get tipsSheetCoverPlayPauseDesc =>
      '在设置的「播放」中开启「封面播放/暂停」，然后点击任意卡片的封面即可播放或暂停。下方控件会隐藏播放按钮以腾出空间。';

  @override
  String get tipsSheetFullScreenPlayerTitle => '全屏播放器';

  @override
  String get tipsSheetFullScreenPlayerDesc => '在任意沉浸卡片上向上滑动即可打开全屏播放器，向下滑动即可关闭。';

  @override
  String get tipsSheetQuickAddAbsorbingTitle => '快速加入收听卡片';

  @override
  String get tipsSheetQuickAddAbsorbingDesc =>
      '在列表页（系列、作者、搜索结果）中向右滑动任意书籍，即可将其立即加入收听队列。';

  @override
  String get tipsSheetShakeExtendSleepTitle => '摇一摇延长睡眠定时';

  @override
  String get tipsSheetShakeExtendSleepDesc =>
      '如果睡眠定时器正在运行，摇动手机即可延长时间。可在设置中的“睡眠定时器”调整延长的分钟数。';

  @override
  String get tipsSheetSeriesNavigationTitle => '系列导航';

  @override
  String get tipsSheetSeriesNavigationDesc =>
      '在任意书籍的详情弹窗中点击系列名称，即可查看该系列的所有书籍，并按阅读顺序排序，每本书的封面都会显示序号徽章。';

  @override
  String get tipsSheetSwipeBetweenBooksTitle => '滑动切换书籍';

  @override
  String get tipsSheetSwipeBetweenBooksDesc =>
      '在收听界面左右滑动即可切换你正在收听的书籍。开启队列模式后，卡片也会作为你的队列使用，因此当前书籍播放结束时会自动播放下一本。';

  @override
  String get tipsSheetTapToSeekTitle => '点击跳转';

  @override
  String get tipsSheetTapToSeekDesc =>
      '点击章节或书籍进度条的任意位置即可直接跳转到对应进度。你也可以拖动进度条以进行更精细的控制。';

  @override
  String get tipsSheetSpeedAdjustedTimeTitle => '实际播放时长';

  @override
  String get tipsSheetSpeedAdjustedTimeDesc =>
      '剩余时间和章节时长会根据你的播放速度自动调整。用 1.5×倍播放？界面显示的时间就是你实际需要的时长。';

  @override
  String get tipsSheetPlaybackHistoryTitle => '播放历史';

  @override
  String get tipsSheetPlaybackHistoryDesc =>
      '点击任意卡片上的历史按钮即可查看所有播放、暂停、跳转和倍速调整的时间线。点击任意事件即可跳回对应位置。';

  @override
  String get tipsSheetAutoRewindTitle => '自动回退';

  @override
  String get tipsSheetAutoRewindDesc =>
      '暂停后恢复播放时，Absorb 会自动回退几秒，确保你不会错过内容。回退时长会根据你离开的时间自动调整。你可以在设置中进行修改。';

  @override
  String get tipsSheetSeriesQueueModeTitle => '系列连播模式';

  @override
  String get tipsSheetSeriesQueueModeDesc =>
      '当你听完某个系列中的一本书时，Absorb 可以自动播放下一本书。请在“设置”中将队列模式更改为“系列”。';

  @override
  String get tipsSheetOfflineModeTitle => '离线模式';

  @override
  String get tipsSheetOfflineModeDesc =>
      '点击“正在收听”界面顶部的绿色云朵即可离线。同步会暂停，不再消耗流量，并且只显示你已下载的内容。离线时云朵为橙色，再点一次即可重新连接。红色云朵表示你已被登出：下载的内容仍可播放，重新登录后收听记录会同步。也可以在设置的“标签长按快捷方式”中让长按某个标签切换离线模式。';

  @override
  String get tipsSheetUpcomingReleasesTitle => '即将上架';

  @override
  String get tipsSheetUpcomingReleasesDesc =>
      '在“系列”标签页中，再次点击该标签即可打开其排序与筛选面板，然后选择“即将上架”，即可按出版日期查看当前系列中已推出和即将推出的新书。';

  @override
  String get tipsSheetPerBookEqTitle => '为每本书单独配置均衡器';

  @override
  String get tipsSheetPerBookEqDesc =>
      '每本书都会记住自己的均衡器设置。为一部科幻巨作调整一次均衡器，下次播放时它的声音依旧。';

  @override
  String get tipsSheetPerBookSpeedTitle => '针对单本有声书的语速设置';

  @override
  String get tipsSheetPerBookSpeedDesc =>
      '播放速度支持书籍单独配置。非虚构内容 1.5x 效率拉满，有声剧 1.0x 原汁原味，省去频繁调整的麻烦。';

  @override
  String get tipsSheetAutoSleepWindowTitle => '自动睡眠时间段';

  @override
  String get tipsSheetAutoSleepWindowDesc => '设定您常睡的时间段，在此时间段内听书，睡眠定时器将自动启用。';

  @override
  String get tipsSheetSleepFadeChimeTitle => '睡眠淡出与提示音';

  @override
  String get tipsSheetSleepFadeChimeDesc =>
      '睡眠定时结束时，音频将逐渐淡出并伴有可选提示音，避免在听书时突然中断。';

  @override
  String get tipsSheetCarModeTitle => '车载模式';

  @override
  String get tipsSheetCarModeDesc => '轻点汽车图标，开启车载模式，让行车操作更安全舒适。';

  @override
  String get tipsSheetAudibleSeriesTitle => '获取 Audible 系列信息';

  @override
  String get tipsSheetAudibleSeriesDesc =>
      '打开任意系列，点击右上角的“更多”图标（三个点），即可从 Audible 获取完整的系列清单，包含缺失以及您尚未开始阅读的书籍。';

  @override
  String get tipsSheetTranscribeBookmarkTitle => '转写书签';

  @override
  String get tipsSheetTranscribeBookmarkDesc =>
      '将任意书签处的音频转为文字，全程在您的设备上完成。在设置的“高级 > 转写”中启用并下载模型，然后点击书签上的“转写” - 文字会保存到其笔记中，方便整理或分享。';

  @override
  String get tipsSheetFindBetweenFormatsTitle => '在有声书和电子书之间跳转';

  @override
  String get tipsSheetFindBetweenFormatsDesc =>
      '开启转写并下载书籍后，暂停并点击播放器上的“在电子书中查找位置”，即可在电子书中定位到您刚刚听到的段落。在阅读器中选中一段文字并点击耳机图标，即可从该处开始播放有声书。';

  @override
  String get tipsSheetShareQuoteTitle => '分享引用';

  @override
  String get tipsSheetShareQuoteDesc =>
      '将电子书划线或书签笔记以图片形式分享，引用覆盖在书籍封面上。在划线和书签面板中寻找分享选项。';

  @override
  String get tipsSheetClipExportTitle => '导出音频片段';

  @override
  String get tipsSheetClipExportDesc =>
      '打开一个书签并点击“导出片段”，即可剪辑并保存一段包含封面图的书籍音频片段 - 非常适合分享精彩片段。';

  @override
  String get tipsSheetAllHighlightsTitle => '所有划线集中一处';

  @override
  String get tipsSheetAllHighlightsDesc =>
      '“全部书签”页面有一个“划线”标签页，汇集了所有书籍的电子书划线。点击一条即可分享或跳回书中。';

  @override
  String get tipsSheetVolumeKeyPagesTitle => '音量键翻页';

  @override
  String get tipsSheetVolumeKeyPagesDesc =>
      '使用音量键翻阅电子书页面。在阅读器设置中启用 - 可正序或镜像方向，音频播放时也可继续使用。';

  @override
  String get tipsSheetSettingsSyncTitle => '设置同步';

  @override
  String get tipsSheetSettingsSyncDesc =>
      '通过您自己的 WebDAV 服务器，在多台设备间保持设置、每本书的速度和收听顺序同步。在设置的“备份和同步”中配置。';

  @override
  String get tipsSheetNavLongPressTitle => '长按底部标签页';

  @override
  String get tipsSheetNavLongPressDesc => '从任意页面长按首页标签即可切换媒体库。长按媒体库标签可直达搜索。';

  @override
  String get tipsSheetReadAlongTitle => '卡片上的伴读';

  @override
  String get tipsSheetReadAlongDesc =>
      '在卡片上点按“伴读”，封面就会让位给朗读的文字。朗读版 EPUB 可直接使用，其他有声书需要开启转写。大小、颜色和打开位置在设置 > 高级 中。';

  @override
  String get tipsSheetJumpUndoTitle => '撤销跳转';

  @override
  String get tipsSheetJumpUndoDesc => '不小心动了进度条？马上点按卡片上的“撤销”，就能回到原来的位置。';

  @override
  String get tipsSheetReaderSwipeTitle => '滑动阅读器播放器';

  @override
  String get tipsSheetReaderSwipeDesc =>
      '在阅读器中播放时，向右或向左滑动小播放器可以跳转，向上滑动可显示其余控制。';

  @override
  String get tipsSheetSentenceModeTitle => '句子模式';

  @override
  String get tipsSheetSentenceModeDesc => '一次只读一句话，页面上不显示其他内容。请在阅读器设置中开启。';

  @override
  String get tipsSheetTapZonesTitle => '自定义点按区';

  @override
  String get tipsSheetTapZonesDesc =>
      '选择点按页面各区域时执行的操作，拖动分隔线可调整方格大小。在阅读器设置中查找“点按区”。';

  @override
  String get tipsSheetAutoScrollTitle => '自动滚动';

  @override
  String get tipsSheetAutoScrollDesc =>
      '在阅读器中点按“自动滚动”，页面会自动翻动。拖动屏幕中部可调整速度，点按可停止。长按按钮可为它设置睡眠定时器。';

  @override
  String get tipsSheetQuickMenuTitle => '长按书籍';

  @override
  String get tipsSheetQuickMenuDesc => '在首页或媒体库中长按书籍即可打开快捷操作，无需进入详情。';

  @override
  String get tipsSheetShareStatsTitle => '分享你的统计';

  @override
  String get tipsSheetShareStatsDesc =>
      '点按统计页上的分享按钮，把一周、一月或一年的听读记录变成图片。内容由你选择。';

  @override
  String get tipsSheetLibrarySpeedTitle => '每个媒体库独立速度';

  @override
  String get tipsSheetLibrarySpeedDesc =>
      '为每个媒体库设置默认速度和跳过时长，让播客比有声书起播更快。可在设置 > 媒体库 中找到。';

  @override
  String get tipsSheetEditLayoutTitle => '调整卡片按钮';

  @override
  String get tipsSheetEditLayoutDesc => '打开卡片上的“更多”并点按铅笔图标，选择卡片上显示哪些按钮以及它们的顺序。';

  @override
  String get tipsSheetAppLookTitle => '封面取色';

  @override
  String get tipsSheetAppLookDesc =>
      '在设置 > 外观 中让应用从正在播放的书籍汲取颜色。“色调”风格会把该颜色贯穿到每个页面。';

  @override
  String get tipsSectionListening => '收听';

  @override
  String get tipsSectionReading => '阅读';

  @override
  String get tipsSectionFinding => '找书';

  @override
  String get tipsSectionSaving => '书签与分享';

  @override
  String get tipsSectionYours => '个性化';

  @override
  String get bookCardUnknownTitle => '未知标题';

  @override
  String get bookCardExplicitBadge => 'E';

  @override
  String get bookCardDone => '完成';

  @override
  String get bookCardSaved => '已保存';

  @override
  String get episodeRowEpisode => '单集';

  @override
  String get episodeRowToday => '今天';

  @override
  String get episodeRowYesterday => '昨天';

  @override
  String episodeRowDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String episodeRowWeeksAgo(int count) {
    return '$count 周前';
  }

  @override
  String episodeRowDurationHm(int hours, int minutes) {
    return '$hours 小时 $minutes 分';
  }

  @override
  String episodeRowDurationM(int minutes) {
    return '$minutes 分';
  }

  @override
  String episodeRowSeasonShort(String number) {
    return 'S$number';
  }

  @override
  String episodeRowEpisodeShort(String number) {
    return 'E$number';
  }

  @override
  String get librarySearchResultsExplicitBadge => 'E';

  @override
  String get librarySearchResultsDone => '完成';

  @override
  String get librarySearchResultsSaved => '已保存';

  @override
  String librarySearchResultsSequence(String number) {
    return '第 $number 部';
  }

  @override
  String get librarySearchResultsUnknownSeries => '未知系列';

  @override
  String get librarySearchResultsUnknownEpisode => '未知单集';

  @override
  String librarySearchResultsBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get libraryGridTilesExplicitBadge => 'E';

  @override
  String get libraryGridTilesDone => '完成';

  @override
  String get libraryGridTilesSaved => '已保存';

  @override
  String libraryGridTilesSequence(String number) {
    return '第 $number 部';
  }

  @override
  String get libraryGridTilesUnknownSeries => '未知系列';

  @override
  String get seriesCardUnknownSeries => '未知系列';

  @override
  String seriesCardBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get cardProgressFineScrubbing => '精细拖动';

  @override
  String get cardProgressQuarterSpeed => '四分之一速度';

  @override
  String get cardProgressHalfSpeed => '半速';

  @override
  String cardProgressChapterPrefix(String number) {
    return '第 $number 章';
  }

  @override
  String get cardEdgeProgressFineScrubbing => '精细拖动';

  @override
  String get cardEdgeProgressQuarterSpeed => '四分之一速度';

  @override
  String get cardEdgeProgressHalfSpeed => '半速';

  @override
  String get authSessionExpired => '会话已过期，请重新登录。';

  @override
  String authCannotReachServer(String url) {
    return '无法访问 $url 处的服务器';
  }

  @override
  String get authInvalidUsernameOrPassword => '用户名或密码无效';

  @override
  String get authTooManyTries => '登录尝试次数过多，请稍等几分钟后重试。';

  @override
  String get authInvalidApiKey => 'API 密钥无效';

  @override
  String get authLoginFailedDetail => '登录失败 - 请检查您的服务器地址和凭据';

  @override
  String get authUnexpectedServerResponse => '服务器返回了意外响应';

  @override
  String authServerError(int status) {
    return '服务器返回意外响应（HTTP $status）';
  }

  @override
  String get authLoginBlocked => '登录请求被防火墙（WAF）拦截，请检查您服务器的防火墙配置。';

  @override
  String get authRateLimited => '登录请求过于频繁被限流，请稍后重试。';

  @override
  String get authServerTemporarilyDown => '服务器暂时不可用，请稍后重试。';

  @override
  String get authLoginEndpointMissing => '该路径没有登录接口，请检查 URL。';

  @override
  String get authTimeout => '连接超时：服务器响应过慢。';

  @override
  String get authDnsError => '无法解析服务器域名（DNS），请检查地址。';

  @override
  String get authTlsError => 'TLS 握手失败。自签名证书请开启「信任所有证书」，否则可能被代理拦截。';

  @override
  String get authConnectionRefused => '连接被拒绝：该地址或端口没有服务在监听。';

  @override
  String get authConnectionReset => '连接被重置：通常是代理或防火墙拦截了 App。';

  @override
  String get authHttp2Error => '服务器提前关闭连接，代理可能只支持 HTTP/2。';

  @override
  String get authNetworkError => '网络请求失败，请检查网络后重试。';

  @override
  String get authSsoUnexpectedResponse => 'SSO 返回了意外响应';

  @override
  String get authSwitchedToLocalServer => '已切换到本地服务器';

  @override
  String get authSwitchedToRemoteServer => '已切换到远程服务器';

  @override
  String get offlineReasonNetworkLost => '网络连接已断开，已切换到离线模式';

  @override
  String get offlineReasonServerUnreachable => '无法连接服务器，已切换到离线模式';

  @override
  String get lpDeletedFinishedDownload => '已删除已完成的下载';

  @override
  String lpSubscribedPodcastDownloading(String showTitle, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在下载 $count 个新单集',
      one: '正在下载 1 个新单集',
    );
    return '$showTitle: $_temp0';
  }

  @override
  String lpSubscribedEpisodeAddedStart(String showTitle) {
    return '$showTitle 已添加到队列顶部';
  }

  @override
  String lpSubscribedEpisodeAddedSecond(String showTitle) {
    return '$showTitle 已添加到队列第 2 位';
  }

  @override
  String lpSubscribedEpisodeAddedEnd(String showTitle) {
    return '$showTitle 已添加到队列末尾';
  }

  @override
  String lpSubscribedEpisodeDownloaded(String showTitle) {
    return '已下载 $showTitle 的新单集';
  }

  @override
  String get statsWeekStartsOn => '每周从哪一天开始';

  @override
  String get episodeListNewEpisodePosition => '新单集位置';

  @override
  String get episodeListPositionTop => '队列顶部';

  @override
  String get episodeListPositionSecond => '队列第 2 位';

  @override
  String get episodeListPositionEnd => '队列末尾';

  @override
  String get episodeListPositionNone => '不加入队列';

  @override
  String get episodeListPositionNoneDesc => '仍会通知并下载';

  @override
  String sleepRewindUndoNote(int minutes) {
    return '在 $minutes 分钟内按下播放即可撤销倒回';
  }

  @override
  String lpQueueDownloadingItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '队列: 正在下载 $count 个项目',
      one: '队列: 正在下载 1 个项目',
    );
    return '$_temp0';
  }

  @override
  String lpDownloadingBooks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在下载 $count 本书',
      one: '正在下载 1 本书',
    );
    return '$_temp0';
  }

  @override
  String lpDownloadingEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在下载 $count 个单集',
      one: '正在下载 1 个单集',
    );
    return '$_temp0';
  }

  @override
  String get downloadNotifProgressChannelName => '下载进度';

  @override
  String get downloadNotifProgressChannelDesc => '有声书下载期间显示进度';

  @override
  String get downloadNotifAlertChannelName => '下载提醒';

  @override
  String get downloadNotifAlertChannelDesc => '下载完成或失败时的通知';

  @override
  String get downloadNotifDownloadingTitle => '正在下载…';

  @override
  String downloadNotifActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个下载任务进行中',
      one: '1 个下载任务进行中',
    );
    return '$_temp0';
  }

  @override
  String downloadNotifSlotTitle(String title) {
    return '正在下载: $title';
  }

  @override
  String get downloadNotifStartingLabel => '正在开始…';

  @override
  String get downloadNotifCompleteTitle => '下载完成';

  @override
  String downloadNotifCompleteBody(String title) {
    return '《$title》已经下载好，随时随地开始听吧';
  }

  @override
  String get downloadNotifFailedTitle => '下载失败';

  @override
  String get upcomingNotifChannelName => '扫描即将发布内容';

  @override
  String get upcomingNotifChannelDesc => '显示即将发布扫描的进度';

  @override
  String get upcomingNotifScanTitle => '即将发布内容扫描中';

  @override
  String get upcomingNotifStartingScan => '正在开始扫描…';

  @override
  String upcomingNotifCheckingSeries(
    String seriesName,
    int current,
    int total,
  ) {
    return '正在检查 $seriesName… ($current/$total)';
  }

  @override
  String get upcomingNotifFoundTitle => '查找到即将发布内容！';

  @override
  String upcomingNotifFoundBody(int books, int series) {
    String _temp0 = intl.Intl.pluralLogic(
      series,
      locale: localeName,
      other: '$series 个系列中',
      one: '1 个系列中',
    );
    return '$_temp0有 $books 个即将发布';
  }

  @override
  String get androidAutoTabContinue => '继续';

  @override
  String get androidAutoTabLibrary => '媒体库';

  @override
  String get androidAutoTabDownloads => '下载';

  @override
  String get settingsSearchHint => '搜索设置...';

  @override
  String get settingsSearchNoResults => '没有匹配的设置';

  @override
  String get carConnectAutoplay => 'Android Auto 连接时开始播放';

  @override
  String get carConnectAutoplayIos => 'CarPlay 连接时开始播放';

  @override
  String get carConnectAutoplayOnSubtitle => '汽车连接时，您最后收听的书籍会自动开始播放';

  @override
  String get carConnectAutoplayOffSubtitle => '播放等待您按下播放键';

  @override
  String get sectionCar => '车载控制';

  @override
  String get sectionCarIos => '车载控制';

  @override
  String get sectionSiri => 'Siri';

  @override
  String get siriUseWithSiri => '通过 Siri 使用';

  @override
  String get siriStatusOn => '已开启。Siri 可按名称查找并播放你的图书和播客。';

  @override
  String get siriStatusAsk => '允许 Siri 按名称查找并播放你的图书和播客。';

  @override
  String get siriStatusOff => 'Absorb 的 Siri 已关闭。请在 iOS 设置中开启。';

  @override
  String get siriAllow => '允许';

  @override
  String get siriOpenSettings => '打开设置';

  @override
  String get siriThingsToSay => '可以这样说';

  @override
  String get siriExamples =>
      '\"在 Absorb 中播放 [book title]\"\n\"在 Absorb 中播放 [series name]\"\n\"在 Absorb 中播放 [author] 的作品\"\n\"在 Absorb 中播放 [podcast] 的最新一集\"\n\"继续播放 Absorb\"\n\"在 Absorb 中快退\"\n\"在 Absorb 中播放下一章\"\n\"在 Absorb 中设置睡眠定时器\"\n\"在 Absorb 中添加书签\"\n\"我正在 Absorb 里听什么\"';

  @override
  String get siriShortcutsNote =>
      '继续、暂停、跳转、章节、睡眠定时器、书签以及正在播放的内容，即使没有这项权限也能使用。它们同样出现在「快捷指令」App 中，可用于自动化操作和操作按钮。';

  @override
  String get carBookOrder => '车内的书籍顺序';

  @override
  String get carBookOrderReverse => '反转书籍顺序';

  @override
  String get carBookOrderReverseSubtitle => '从 Z 到 A，或最早添加的在前';

  @override
  String get carPodcastOrder => '车内的播客顺序';

  @override
  String get carEpisodesOldestFirst => '最早剧集优先';

  @override
  String get carEpisodesOldestFirstSubtitle => '适合从头开始收听的节目';

  @override
  String get carGroupContinue => '按媒体库分组“继续”';

  @override
  String get carGroupContinueSubtitle => '先显示每个媒体库的文件夹，然后是你最近的 10 项';

  @override
  String get androidAutoCatBooks => '书籍';

  @override
  String get androidAutoCatSeries => '系列';

  @override
  String get androidAutoCatAuthors => '作者';

  @override
  String get androidAutoCatCollections => '书单';

  @override
  String get androidAutoCatPlaylists => '播放列表';

  @override
  String get showTipsAgain => '再次显示提示';

  @override
  String get showTipsAgainSubtitle => '恢复你已关闭的功能提示';

  @override
  String get tipsRestored => '已恢复提示';

  @override
  String get resetSpeedPresets => '重置速度预设';

  @override
  String get resetSpeedPresetsSubtitle => '恢复默认的播放速度选项';

  @override
  String get speedPresetsReset => '速度预设已重置';

  @override
  String get editAuthor => '编辑作者';

  @override
  String get authorName => '名称';

  @override
  String get authorImage => '作者照片';

  @override
  String get authorRemoveImage => '移除照片';

  @override
  String get authorRemoveImageTitle => '移除作者照片？';

  @override
  String get authorRemoveImageConfirm => '这将删除服务器上的照片。';

  @override
  String get authorImageRemoved => '照片已移除';

  @override
  String get authorImageFailed => '无法更新作者照片';

  @override
  String get authorUpdated => '作者已更新';

  @override
  String get authorUpdateFailed => '无法更新作者';

  @override
  String get authorMatched => '已根据匹配更新作者';

  @override
  String get authorNoMatchFound => '未找到匹配';

  @override
  String authorMergedInto(String name) {
    return '已合并到 $name';
  }

  @override
  String get authorQuickMatchHint => '从所选区域的 Audible 获取姓名、ASIN、描述和照片。';

  @override
  String get region => '区域';

  @override
  String get editTabDetails => '详情';

  @override
  String get editTabCover => '封面';

  @override
  String get editTabMatch => '匹配';

  @override
  String get editTabEmbed => '嵌入';

  @override
  String get chapterEditorTitle => '编辑章节';

  @override
  String get chapterNotConnected => '未连接到服务器';

  @override
  String get chapterErrorFirstNotZero => '第一章必须从 0:00 开始';

  @override
  String get chapterErrorStartAfterPrevious => '开始时间必须在上一个章节之后';

  @override
  String get chapterErrorStartBeforeEnd => '开始时间必须在书籍结束之前';

  @override
  String get chapterErrorTitleRequired => '必须填写标题';

  @override
  String get chapterEditStartTitle => '编辑开始时间';

  @override
  String get chapterTimeHintSeconds => '秒';

  @override
  String get chapterTimeHintFull => 'HH:MM:SS 或秒';

  @override
  String get chapterInvalidTime => '时间无效';

  @override
  String get chapterLocked => '章节已锁定';

  @override
  String get chapterAllLocked => '所有章节均已锁定';

  @override
  String chapterTrackTitle(int number) {
    return '第 $number 轨';
  }

  @override
  String get chapterNoAudioForPosition => '此位置没有音频';

  @override
  String get chapterCouldNotPlayPreview => '无法播放预览';

  @override
  String chapterStartSetTo(String time) {
    return '开始时间已设为 $time';
  }

  @override
  String get chapterAddNumberedTitle => '添加编号章节';

  @override
  String chapterNextPreview(String first, String second) {
    return '下一章: 「$first」、「$second」...';
  }

  @override
  String get chapterHowMany => '章节数量';

  @override
  String get add => '添加';

  @override
  String get chapterCountRange => '请输入 1 到 150 之间的数字';

  @override
  String get chapterTitlesUpdated => '章节标题已更新';

  @override
  String get chaptersApplied => '章节已应用';

  @override
  String get chapterDiscardTitle => '放弃更改？';

  @override
  String get chapterDiscardMessage => '还原为已保存的章节。';

  @override
  String get chapterRemoveAllTitle => '移除所有章节？';

  @override
  String get chapterRemoveAllMessage => '这将移除本书的所有章节。';

  @override
  String get chapterAllRemoved => '所有章节已移除';

  @override
  String get chapterFixHighlighted => '请先修复高亮显示的章节';

  @override
  String get chaptersUpdated => '章节已更新';

  @override
  String get chapterReadAlongOnly => '本书的章节来自伴读电子书，无法编辑';

  @override
  String get ok => '确定';

  @override
  String get chapterSaveButton => '保存章节';

  @override
  String get chapterAddHint => '添加章节（例如「Chapter 01」）';

  @override
  String get chapterAddTooltip => '添加章节';

  @override
  String get chapterRemoveAll => '全部移除';

  @override
  String get chapterShiftTimes => '平移时间';

  @override
  String get chapterFromTracks => '从音轨';

  @override
  String get chapterLookup => '查找';

  @override
  String get chapterShowSeconds => '显示秒数';

  @override
  String chapterWindowMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get chapterLoopCut => '循环播放剪辑';

  @override
  String get chapterFindStart => '查找章节开头';

  @override
  String get chapterFindStartListening => '正在试听标记点附近';

  @override
  String get chapterFindStartNone => '这里听不出章节开头';

  @override
  String get chapterFindStartWider => '扩大搜索范围';

  @override
  String get chapterFindStartCeiling => '已在标记点前后各搜索半小时。章节开头还要更远，或者根本没有章节播报。';

  @override
  String get chapterFindStartStrong => '听起来像本章开头';

  @override
  String get chapterFindStartMaybe => '有类似章节开头的措辞';

  @override
  String chapterFindStartGap(String seconds) {
    return '$seconds 秒间隔';
  }

  @override
  String chapterFindStartRange(String from, String to) {
    return '已搜索 $from 至 $to';
  }

  @override
  String get chapterFindStartNeedsModel => '请先在设置中开启转录并下载模型';

  @override
  String get chapterFindStartUseThis => '使用这里';

  @override
  String chapterFindStartTitle(String title) {
    return '标题：$title';
  }

  @override
  String get chapterShiftBySeconds => '平移（秒）';

  @override
  String get chapterShiftHint => '平移所有未锁定的章节。使用负值可将其提前。';

  @override
  String get chapterTitleHint => '章节标题';

  @override
  String get chapterStopPreview => '停止预览';

  @override
  String get chapterPreviewFromHere => '从此处预览';

  @override
  String get chapterScrubHint => '拖动到准确位置，然后设置';

  @override
  String chapterStartAt(String time) {
    return '从 $time 开始';
  }

  @override
  String get chapterUnlock => '解锁';

  @override
  String get chapterLock => '锁定';

  @override
  String get chapterInsertBelow => '在下方插入';

  @override
  String get chapterFindTitle => '查找章节';

  @override
  String get chapterFindSubtitle => '通过 ASIN 从 Audible/Audnexus 查找章节。';

  @override
  String get chapterEnterAsin => '输入 ASIN';

  @override
  String get chapterLookupFailed => '查找失败 - 请检查 ASIN';

  @override
  String get chapterNoChaptersFound => '未找到该 ASIN 的章节';

  @override
  String get chapterRemoveBranding => '移除 Audible 品牌片头/片尾';

  @override
  String chapterFoundCount(int count) {
    return '找到 $count 个章节';
  }

  @override
  String chapterAudibleVsBook(String audible, String book) {
    return 'Audible $audible - 书本 $book';
  }

  @override
  String get chapterAudibleLonger => 'Audible 版本比您的文件更长 - 后面的章节可能无法对齐。';

  @override
  String get chapterAudibleShorter => 'Audible 版本比您的文件更短 - 章节可能无法对齐。';

  @override
  String get chapterTitlesOnly => '仅标题';

  @override
  String get chapterApplyChapters => '应用章节';

  @override
  String get coverSearchTitle => '搜索封面';

  @override
  String get coverSearchRefineHint => '优化标题/作者以整理搜索结果 - 这不会更改书籍。';

  @override
  String get coverNoneFound => '未找到封面';

  @override
  String get coverEnterTitleFirst => '请先输入标题';

  @override
  String get coverUpdated => '封面已更新';

  @override
  String get coverCouldNotUpdate => '无法更新封面';

  @override
  String get coverApply => '应用封面';

  @override
  String get coverUnknownResolution => '未知分辨率';

  @override
  String get embedIntro => '将元数据嵌入音频文件，包括封面图片和章节。';

  @override
  String get embedBackupOption => '先备份音频文件';

  @override
  String get embedNoteInFolder => '元数据将嵌入您有声读物文件夹中的音频音轨。';

  @override
  String get embedNoteMultiTrack => '章节不会嵌入多音轨有声读物。';

  @override
  String get embedNoteNavigateAway => '任务开始后，您可以离开此页面。';

  @override
  String get embedStartButton => '开始嵌入元数据';

  @override
  String embedProgress(String percent) {
    return '正在嵌入 $percent%';
  }

  @override
  String get embedProgressIndeterminate => '正在嵌入...';

  @override
  String taskProgressKeepsRunning(String percent) {
    return '$percent% - 离开此页面也会继续运行';
  }

  @override
  String get taskStarting => '正在开始...';

  @override
  String get embedBackupNoteIntro => '您的原始音频文件的备份将存储在服务器上的 ';

  @override
  String embedBackupNotePath(String itemId) {
    return '/metadata/cache/items/$itemId/';
  }

  @override
  String get embedBackupNoteOutro => '。请定期清理项目缓存。';

  @override
  String get embedDialogTitle => '嵌入元数据';

  @override
  String embedConfirmMessage(int count, String backup) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '# 个音频文件',
      one: '# 个音频文件',
    );
    return '将元数据嵌入 $_temp0？您的音频文件将被重写$backup。';
  }

  @override
  String get embedConfirmBackupClause => '（将先备份原件）';

  @override
  String get embedConfirmAction => '嵌入';

  @override
  String get embedCouldNotStart => '无法开始嵌入';

  @override
  String get embedStarted => '嵌入已开始';

  @override
  String get embedComplete => '嵌入完成';

  @override
  String get embedFailed => '嵌入失败';

  @override
  String get encodeComplete => '转码完成';

  @override
  String get encodeFailedTask => '转码失败';

  @override
  String encodeProgress(String percent) {
    return '正在转码 $percent%';
  }

  @override
  String get encodeProgressIndeterminate => '正在转码...';

  @override
  String get adminApiKeys => 'API 密钥';

  @override
  String get adminApiKeysSubtitle => '程序化访问令牌';

  @override
  String get adminApiKeysNewTitle => '新建 API 密钥';

  @override
  String get adminApiKeysName => '名称';

  @override
  String get adminApiKeysNameHint => '例如 Home Assistant';

  @override
  String get adminApiKeysOwner => '用户';

  @override
  String get adminApiKeysExpiration => '有效期';

  @override
  String get adminApiKeysActive => '激活';

  @override
  String get adminApiKeysActiveSub => '密钥创建后立即可用';

  @override
  String get adminApiKeysInactive => '未激活';

  @override
  String get adminApiKeysExpired => '已过期';

  @override
  String get adminApiKeysCreate => '创建密钥';

  @override
  String get adminApiKeysCreated => 'API 密钥已创建';

  @override
  String get adminApiKeysTokenLabel => '您的新 API 密钥';

  @override
  String get adminApiKeysCopyWarning => '请立即复制此密钥。出于安全考虑，它将不再显示。';

  @override
  String get adminApiKeysCopy => '复制';

  @override
  String get adminApiKeysCopied => '已复制到剪贴板';

  @override
  String get adminApiKeysDone => '完成';

  @override
  String get adminApiKeysDeleteTitle => '撤销 API 密钥？';

  @override
  String get adminApiKeysDeleted => 'API 密钥已撤销';

  @override
  String get adminApiKeysRevoke => '撤销';

  @override
  String get adminApiKeysSetActive => '设为激活';

  @override
  String get adminApiKeysSetInactive => '设为未激活';

  @override
  String get adminApiKeysFailedCreate => '无法创建 API 密钥';

  @override
  String get adminApiKeysFailedDelete => '无法撤销 API 密钥';

  @override
  String get adminApiKeysFailedUpdate => '无法更新 API 密钥';

  @override
  String get adminApiKeysEmpty => '还没有 API 密钥';

  @override
  String get adminApiKeysEmptySub => '创建一个，让应用和脚本能够访问您的服务器';

  @override
  String get adminApiKeysNeverUsed => '从未使用';

  @override
  String get adminApiKeysNeverExpires => '永不过期';

  @override
  String get adminApiKeysNameRequired => '请输入名称';

  @override
  String get adminApiKeysUserRequired => '请选择用户';

  @override
  String get adminApiKeysExpNever => '永不';

  @override
  String get adminApiKeysExp7d => '7 天';

  @override
  String get adminApiKeysExp30d => '30 天';

  @override
  String get adminApiKeysExp90d => '90 天';

  @override
  String get adminApiKeysExp1y => '1 年';

  @override
  String adminApiKeysLastUsed(String time) {
    return '最后使用于 $time';
  }

  @override
  String adminApiKeysExpiresOn(String date) {
    return '将于 $date 到期';
  }

  @override
  String adminApiKeysDeleteContent(String name) {
    return '撤销「$name」？使用此密钥的应用将立即失去访问权限。';
  }

  @override
  String get endOfEpisode => '本集结束';

  @override
  String get sleepTimerSheetEpisodeSleepStart => '在本集结束时睡眠';

  @override
  String get bookmarkListen => '试听';

  @override
  String get bookmarkPause => '暂停';

  @override
  String get bookmarkPreviewFailed => '无法播放此位置。';

  @override
  String get clipExport => '导出片段';

  @override
  String get clipJumpToStart => '跳到开头';

  @override
  String get clipJumpToEnd => '跳到结尾';

  @override
  String get clipSetStart => '设置开始';

  @override
  String get clipSetEnd => '设置结束';

  @override
  String get clipInLabel => '入点';

  @override
  String get clipOutLabel => '出点';

  @override
  String get clipSave => '保存片段';

  @override
  String clipExportSaved(String filename) {
    return '已保存 $filename';
  }

  @override
  String get clipExportClamped => '片段已保存，已缩短至此音轨结尾';

  @override
  String get clipExportFailed => '无法导出片段。';

  @override
  String get clipDownloadToExport => '请先下载此书，以便在 iPhone 上导出片段。';

  @override
  String get fsPickerTitle => '选择文件夹';

  @override
  String get fsServerRoot => '服务器根目录';

  @override
  String get fsEmptyFolder => '此处没有子文件夹';

  @override
  String get fsUseThisFolder => '使用此文件夹';

  @override
  String get adminLibrariesManage => '媒体库';

  @override
  String get adminLibrariesManageSubtitle => '创建、编辑和排序';

  @override
  String get adminUploadTitle => '上传媒体';

  @override
  String get adminUploadSubtitle => '从文件添加书籍和播客';

  @override
  String get adminUploadNoLibraries => '请先创建媒体库，再上传媒体。';

  @override
  String get adminUploadDestination => '目标位置';

  @override
  String get adminUploadFolder => '媒体库文件夹';

  @override
  String get adminUploadDetails => '项目详情';

  @override
  String get adminUploadOptional => '可选';

  @override
  String get adminUploadAutoMetadata => '自动获取元数据';

  @override
  String get adminUploadAutoMetadataSubtitle => '从最佳匹配填写标题、作者和系列';

  @override
  String get adminUploadMetadataProvider => '元数据提供商';

  @override
  String get adminUploadMetadataSearching => '正在搜索元数据...';

  @override
  String get adminUploadMetadataNoResults => '未找到匹配的元数据。您仍可上传此项目。';

  @override
  String get adminUploadMetadataFailed => '无法搜索元数据。您仍可上传此项目。';

  @override
  String get adminUploadDestinationPreview => '服务器目标位置';

  @override
  String get adminUploadFiles => '文件';

  @override
  String adminUploadSelectedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String get adminUploadChooseFiles => '选择文件';

  @override
  String get adminUploadAddFiles => '添加文件';

  @override
  String get adminUploadBookFilesHint => '选择音频或电子书文件。您也可以包含封面和元数据文件。';

  @override
  String get adminUploadPodcastFilesHint => '选择一个或多个音频文件。您也可以包含封面和元数据文件。';

  @override
  String get adminUploadUnsupportedFiles => '某些所选文件不受 Audiobookshelf 支持。';

  @override
  String get adminUploadFilePickerFailed => '无法打开所选文件。';

  @override
  String get adminUploadTitleRequired => '请输入标题';

  @override
  String get adminUploadLibraryRequired => '请选择媒体库';

  @override
  String get adminUploadFolderRequired => '请选择媒体库文件夹';

  @override
  String get adminUploadFilesRequired => '请至少选择一个文件';

  @override
  String get adminUploadPodcastFileRequired => '请为此播客至少选择一个音频文件。';

  @override
  String get adminUploadBookFileRequired => '请为此书籍至少选择一个音频或电子书文件。';

  @override
  String get adminUploadPathCheckFailed => '无法检查目标文件夹。未上传任何内容。';

  @override
  String get adminUploadDestinationExists => '该目标文件夹已存在于服务器上。';

  @override
  String adminUploadDestinationUsedBy(String title) {
    return '该目标位置已被「$title」使用。';
  }

  @override
  String get adminUploadAddToExistingTitle => '文件夹已存在';

  @override
  String adminUploadAddToExisting(String title) {
    return '该文件夹属于《$title》。将文件添加到这里吗？服务器会在下次扫描时收录它们。';
  }

  @override
  String get adminUploadAddToExistingNoItem => '服务器上已存在该文件夹。要将文件添加进去吗？';

  @override
  String get adminUploadAddToBook => '添加到已有图书';

  @override
  String get adminUploadAddToBookHint => '搜索此图书馆';

  @override
  String get adminUploadNoBooksFound => '未找到图书';

  @override
  String adminUploadAddingTo(String title) {
    return '正在向《$title》添加文件';
  }

  @override
  String adminUploadAddedTo(String title) {
    return '已向《$title》添加文件';
  }

  @override
  String get adminUploadTargetNoFolder => '在服务器上找不到该图书的文件夹。';

  @override
  String adminUploadTargetFolderMismatch(String preview, String folder) {
    return '服务器会把这些文件放到《$preview》，而不是该图书的文件夹《$folder》。未上传任何内容。';
  }

  @override
  String get adminUploadUploading => '正在上传...';

  @override
  String adminUploadProgress(int percent) {
    return '正在上传 $percent%';
  }

  @override
  String get adminUploadButton => '上传';

  @override
  String adminUploadComplete(String title) {
    return '已上传「$title」';
  }

  @override
  String get adminUploadFailed => '上传失败';

  @override
  String adminUploadFailedReason(String error) {
    return '上传失败: $error';
  }

  @override
  String get adminUploadReselectFiles => '重试前请重新选择文件。';

  @override
  String get adminServerSettings => '服务器设置';

  @override
  String get adminServerSettingsSubtitle => '扫描器、存储和排序';

  @override
  String get adminAuthentication => '身份验证';

  @override
  String get adminAuthenticationSubtitle => '密码与 OpenID Connect 登录';

  @override
  String get adminStats => '统计信息';

  @override
  String get adminStatsSubtitle => '媒体库和收听总数';

  @override
  String get adminAllSessions => '全部会话';

  @override
  String get adminAllSessionsSubtitle => '查看和管理所有收听会话';

  @override
  String get adminSessionsAllUsers => '所有用户';

  @override
  String get adminSessionsEmpty => '暂无会话';

  @override
  String get statsLibraryTotals => '媒体库总计';

  @override
  String get statsTotalItems => '项目';

  @override
  String get statsAudioFiles => '音频文件';

  @override
  String get statsTotalSize => '总大小';

  @override
  String get statsBooks => '书籍';

  @override
  String get statsPodcasts => '播客';

  @override
  String get statsBooksSize => '书籍大小';

  @override
  String get statsYearReview => '年度回顾';

  @override
  String get statsNoYearData => '今年没有数据';

  @override
  String get statsListeningTime => '收听时长';

  @override
  String get statsSessions => '会话';

  @override
  String get statsBooksAdded => '添加的书籍';

  @override
  String get statsAuthorsAdded => '添加的作者';

  @override
  String get statsTopAuthors => '热门作者';

  @override
  String get statsTopNarrators => '热门朗读者';

  @override
  String get statsTopGenres => '热门体裁';

  @override
  String get srvScannerSection => '扫描器';

  @override
  String get srvFindCovers => '查找封面';

  @override
  String get srvCoverProvider => '封面提供商';

  @override
  String get srvParseSubtitles => '从文件名解析副标题';

  @override
  String get srvPreferMatched => '优先使用匹配到的元数据';

  @override
  String get srvDisableWatcher => '禁用文件夹监视器';

  @override
  String get srvStorageSection => '存储';

  @override
  String get srvStoreCover => '将封面与项目一起存储';

  @override
  String get srvStoreMetadata => '将元数据与项目一起存储';

  @override
  String get srvMetadataFormat => '元数据文件格式';

  @override
  String get srvFormatSection => '显示和格式';

  @override
  String get srvDateFormat => '日期格式';

  @override
  String get srvTimeFormat => '时间格式';

  @override
  String get srvLanguage => '服务器语言';

  @override
  String get srvChromecast => 'Chromecast 支持';

  @override
  String get srvAllowIframe => '允许 iframe 嵌入';

  @override
  String get srvSortingSection => '排序';

  @override
  String get srvIgnorePrefixes => '排序时忽略前缀';

  @override
  String get srvSortingPrefixes => '排序前缀';

  @override
  String get srvAddPrefix => '添加前缀';

  @override
  String get srvSave => '保存设置';

  @override
  String get srvSavePrefixes => '保存前缀';

  @override
  String get srvSaved => '设置已保存';

  @override
  String get srvSaveFailed => '无法保存设置';

  @override
  String get srvPrefixesSaved => '排序前缀已更新';

  @override
  String get authSetLoadFailed => '无法加载身份验证设置';

  @override
  String get authSetCustomMessage => '登录页自定义消息';

  @override
  String get authSetMessage => '消息';

  @override
  String get authSetPasswordAuth => '密码身份验证';

  @override
  String get authSetOpenId => 'OpenID Connect 身份验证';

  @override
  String get authSetGuide => '设置指南';

  @override
  String get authSetIssuerUrl => '颁发者 URL';

  @override
  String get authSetAutoPopulate => '自动填充';

  @override
  String get authSetAuthorizeUrl => '授权 URL';

  @override
  String get authSetTokenUrl => '令牌 URL';

  @override
  String get authSetUserinfoUrl => '用户信息 URL';

  @override
  String get authSetJwksUrl => 'JWKS URL';

  @override
  String get authSetLogoutUrl => '注销 URL';

  @override
  String get authSetClientId => '客户端 ID';

  @override
  String get authSetClientSecret => '客户端密钥';

  @override
  String get authSetSigningAlgorithm => '签名算法';

  @override
  String get authSetRedirectUris => '允许的移动端重定向 URI';

  @override
  String get authSetRedirectUrisInfo =>
      '登录后应用只能返回到这些地址。Absorb 使用 absorb://oauth。仅填写星号（*）时允许任意地址。';

  @override
  String get authSetAddRedirectUri => '添加 URI';

  @override
  String get authSetAddAbsorbRedirect => '添加 absorb://oauth';

  @override
  String get authSetSubfolder => '重定向 URL 的子文件夹';

  @override
  String get authSetSubfolderNone => '无';

  @override
  String get authSetWebRedirectInfo => '在 OAuth 提供方中允许这些 URL，以便登录后能返回 Web 应用：';

  @override
  String get authSetButtonText => '按钮文本';

  @override
  String get authSetMatchExisting => '匹配现有用户的方式';

  @override
  String get authSetMatchNone => '不匹配';

  @override
  String get authSetMatchEmail => '邮箱';

  @override
  String get authSetMatchUsername => '用户名';

  @override
  String get authSetMatchExistingInfo => '用于关联现有用户。关联后，将按提供方返回的唯一 ID 匹配用户。';

  @override
  String get authSetAutoLaunch => '自动启动';

  @override
  String get authSetAutoLaunchInfo =>
      '从 Web 登录页自动打开提供方。/login?autoLaunch=0 可跳过。';

  @override
  String get authSetAutoRegister => '自动注册';

  @override
  String get authSetAutoRegisterInfo => '用户登录后自动创建新账户';

  @override
  String get authSetClaimsInfo => '留空可关闭组和权限分配。新用户将获得「用户」角色。';

  @override
  String get authSetGroupClaim => '组声明';

  @override
  String get authSetGroupClaimInfo =>
      '列出用户所属组的声明，通常为 groups。名为 admin、user 或 guest 的组会设置角色，取其中最高者。若没有匹配的组，将拒绝登录。';

  @override
  String get authSetPermsClaim => '高级权限声明';

  @override
  String get authSetPermsClaimInfo =>
      '包含非管理员用户权限的声明。若缺少该声明将拒绝登录，未列出的选项视为关闭。预期格式:';

  @override
  String get authSetRestartNote => '保存后请重启服务器以应用 OpenID Connect 更改。';

  @override
  String get authSetNoChanges => '没有可保存的更改';

  @override
  String get authSetNeedOneMethod => '至少启用一种登录方式';

  @override
  String authSetFieldRequired(String field) {
    return '$field 为必填项';
  }

  @override
  String authSetInvalidRedirectUri(String uri) {
    return '重定向 URI 无效: $uri';
  }

  @override
  String get authSetAsteriskAlone => '星号（*）必须是唯一的重定向 URI';

  @override
  String authSetInvalidClaim(String field) {
    return '$field 不是有效的声明名称';
  }

  @override
  String authSetIssuerFailed(String error) {
    return '无法读取颁发者: $error';
  }

  @override
  String get libNoneYet => '还没有媒体库';

  @override
  String get libReorderFailed => '无法保存新顺序';

  @override
  String get libDeleteTitle => '删除媒体库？';

  @override
  String get libDeleteBody => '这将从服务器上永久移除该媒体库及其所有项目。';

  @override
  String get libDeleted => '媒体库已删除';

  @override
  String get libDeleteFailed => '无法删除媒体库';

  @override
  String libFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件夹',
      one: '1 个文件夹',
    );
    return '$_temp0';
  }

  @override
  String get libNewTitle => '新建媒体库';

  @override
  String get libEditTitle => '编辑媒体库';

  @override
  String get libName => '媒体库名称';

  @override
  String get libMediaType => '媒体类型';

  @override
  String get libMediaBook => '书籍';

  @override
  String get libMediaPodcast => '播客';

  @override
  String get libProvider => '元数据提供商';

  @override
  String get libIcon => '图标';

  @override
  String get libFolders => '文件夹';

  @override
  String get libAddFolder => '添加文件夹';

  @override
  String get libNoFolders => '至少添加一个文件夹';

  @override
  String get libAdvanced => '高级设置';

  @override
  String get libCoverShape => '封面形状';

  @override
  String get libCoverSquare => '方形';

  @override
  String get libCoverStandard => '标准';

  @override
  String get libDisableWatcher => '禁用文件夹监视器';

  @override
  String get libSkipAsin => '跳过已含 ASIN 的书籍匹配';

  @override
  String get libSkipIsbn => '跳过已含 ISBN 的书籍匹配';

  @override
  String get libHideSingleSeries => '隐藏单本书系列';

  @override
  String get libAudiobooksOnly => '仅有声书';

  @override
  String get libEpubScripted => '允许脚本化 ePub 内容';

  @override
  String get libLaterBooksOnly => '“继续系列”中仅显示之后的书籍';

  @override
  String get libPodcastRegion => '播客搜索区域';

  @override
  String get libMarkPercent => '完成于进度 %';

  @override
  String get libMarkTime => '完毕时剩余秒数';

  @override
  String get libAutoScan => '自动扫描计划 (cron)';

  @override
  String get libCreate => '创建媒体库';

  @override
  String get libUpdate => '保存更改';

  @override
  String get libNameRequired => '请输入媒体库名称';

  @override
  String get libCreated => '媒体库已创建';

  @override
  String get libCreateFailed => '无法创建媒体库';

  @override
  String get libUpdated => '媒体库已更新';

  @override
  String get libUpdateFailed => '无法更新媒体库';

  @override
  String get libRemoveFoldersTitle => '移除文件夹？';

  @override
  String get libRemoveFoldersBody => '移除文件夹会将该文件夹中的项目从媒体库中删除。此操作无法撤销。';

  @override
  String get readEbook => '阅读';

  @override
  String get chooseEbookVersion => '选择电子书版本';

  @override
  String get ebookPrimaryVersion => '服务端默认';

  @override
  String get ebookChooseHoldHint => '长按某个版本可设为默认';

  @override
  String get ebookLocalDefault => '本地默认';

  @override
  String ebookDefaultSet(Object name) {
    return '已设为默认版本：$name';
  }

  @override
  String get ebookDefaultCleared => '已恢复为服务端默认版本';

  @override
  String get ebookAlreadyDefault => '已是默认版本';

  @override
  String get fileSize => '大小';

  @override
  String get homeTapCardToResume => '点按卡片继续收听，长按查看详情。';

  @override
  String get libraryTabLists => '书单';

  @override
  String get statsYearInReview => '年度回顾';

  @override
  String statsYirNothingYet(int year) {
    return '$year年还没有收听记录';
  }

  @override
  String get statsYirBooksFinished => '听完的书';

  @override
  String get statsYirSessions => '收听次数';

  @override
  String get statsYirBooksListened => '听过的书';

  @override
  String get statsYirTopMonth => '收听最多的月份';

  @override
  String get statsYirTopNarrator => '收听最多的朗读者';

  @override
  String get statsYirLongestFinished => '听完最长的书';

  @override
  String get speedPresetsHint => '点按 + 可将当前速度存为预设，长按预设可删除。';

  @override
  String get monthShortJan => '1月';

  @override
  String get monthShortFeb => '2月';

  @override
  String get monthShortMar => '3月';

  @override
  String get monthShortApr => '4月';

  @override
  String get monthShortMay => '5月';

  @override
  String get monthShortJun => '6月';

  @override
  String get monthShortJul => '7月';

  @override
  String get monthShortAug => '8月';

  @override
  String get monthShortSep => '9月';

  @override
  String get monthShortOct => '10月';

  @override
  String get monthShortNov => '11月';

  @override
  String get monthShortDec => '12月';

  @override
  String get monthFullJan => '1月';

  @override
  String get monthFullFeb => '2月';

  @override
  String get monthFullMar => '3月';

  @override
  String get monthFullApr => '4月';

  @override
  String get monthFullMay => '5月';

  @override
  String get monthFullJun => '6月';

  @override
  String get monthFullJul => '7月';

  @override
  String get monthFullAug => '8月';

  @override
  String get monthFullSep => '9月';

  @override
  String get monthFullOct => '10月';

  @override
  String get monthFullNov => '11月';

  @override
  String get monthFullDec => '12月';

  @override
  String get wordingClassicTitle => '经典播放用语';

  @override
  String get wordingClassicOnSubtitle => '使用“播放”“正在播放”“已完成”这类说法';

  @override
  String get wordingClassicOffSubtitle => '使用“收听”“正在收听”“已完成”这类说法';

  @override
  String get classicAbsorb => '播放';

  @override
  String get classicAbsorbing => '播放中...';

  @override
  String get classicAbsorbAgain => '再次播放';

  @override
  String get classicDownloadToAbsorb => '下载后播放';

  @override
  String get classicFullyAbsorbed => '已完成';

  @override
  String get classicFullyAbsorbAction => '标记为已完成';

  @override
  String get classicFullyAbsorbAllAction => '全部标记为已完成';

  @override
  String get classicAddToAbsorbing => '添加到正在播放';

  @override
  String get classicAbsorbNext => '接下来播放';

  @override
  String get classicAbsorbLast => '最后播放';

  @override
  String get classicAbsorbNextAdded => '已加入正在播放，排在下一位';

  @override
  String get classicRemoveFromAbsorbing => '从正在播放中移除';

  @override
  String get classicAddedToAbsorbing => '已添加到正在播放';

  @override
  String get classicRemovedFromAbsorbing => '已从正在播放中移除';

  @override
  String classicEpisodeListAddedToAbsorbing(String title) {
    return '已将「$title」添加到正在播放';
  }

  @override
  String classicPlaylistDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到正在播放';
  }

  @override
  String classicCollectionDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到正在播放';
  }

  @override
  String classicSectionDetailAddedToAbsorbing(String title) {
    return '已将「$title」添加到正在播放';
  }

  @override
  String get classicAbsorbingTitle => '正在播放';

  @override
  String get classicAppShellAbsorbingTab => '正在播放';

  @override
  String get classicStartScreenAbsorb => '正在播放';

  @override
  String get classicSectionAbsorbingCards => '播放器卡片';

  @override
  String get classicMergeLibraries => '统一正在播放';

  @override
  String get classicMergeLibrariesInfoTitle => '统一正在播放';

  @override
  String get classicMergeLibrariesInfoContent =>
      '启用后，“正在播放”页面会将所有媒体库中的书籍和播客集中显示、统一排队。禁用时，该页面和手动队列仅限当前媒体库或媒体类型。';

  @override
  String get classicMergeLibrariesOnSubtitle => '正在播放页面显示来自所有媒体库的项目';

  @override
  String get classicMergeLibrariesOffSubtitle => '正在播放页面仅显示当前媒体库';

  @override
  String get classicAbsorbingNothingAbsorbingYet => '暂无正在播放的内容';

  @override
  String get classicMarkAsFullyAbsorbedQuestion => '标记为已完成？';

  @override
  String get classicFullyAbsorbSeries => '将系列全部标记为已完成？';

  @override
  String get classicWhenAbsorbed => '当播放完成时';

  @override
  String get classicWhenAbsorbedInfoTitle => '当播放完成时';

  @override
  String get classicWhenAbsorbedSubtitle => '一本书或一集播放完后，播放器卡片的处理方式';

  @override
  String get classicDeleteAbsorbedDownloads => '删除已完成的下载';

  @override
  String get classicDeleteAbsorbedDownloadsInfoTitle => '删除已完成的下载';

  @override
  String get classicLoginTagline => '开始聆听之旅';

  @override
  String get classicTipsSheetQuickAddAbsorbingTitle => '快速加入正在播放';

  @override
  String get classicTipsSheetQuickAddAbsorbingDesc =>
      '在列表页（系列、作者、搜索结果）中向右滑动任意书籍，即可将其立即加入正在播放队列。';

  @override
  String get classicQueueModeInfoManualDesc =>
      '正在播放中的项目就是你的手动队列。一项播放完成后，会自动播放下一个未完成的项目。在书籍或单集上使用“添加到正在播放”，然后在队列面板中调整顺序。';

  @override
  String get classicDesktopManualQueueHint =>
      '在书籍或单集上使用“添加到正在播放”即可加入这里，按此顺序播放。';

  @override
  String get rotationLockTitle => '锁定屏幕旋转';

  @override
  String get rotationLockOnSubtitle => '屏幕保持竖屏';

  @override
  String get rotationLockOffSubtitle => '屏幕可随设备旋转';

  @override
  String get duckTitle => '短暂中断时降低音量';

  @override
  String get duckOnSubtitle => '收到通知或提示时降低音量而非暂停';

  @override
  String get duckOffSubtitle => '收到通知或提示时暂停播放';

  @override
  String get autoSeriesDownloadTitle => '自动下载系列书籍';

  @override
  String get autoSeriesDownloadOnSubtitle => '开始收听系列中的一本书时，自动保持后续书籍已下载';

  @override
  String get autoSeriesDownloadOffSubtitle => '自行在系列菜单中开启系列下载';

  @override
  String get serverLogsEmpty => '暂无服务器日志';

  @override
  String get serverLogsNoMatch => '没有匹配的日志';

  @override
  String get serverLogsLoadFailed => '无法加载服务器日志';

  @override
  String get serverLogsDisplay => '最低显示级别';

  @override
  String get serverLogsLevel => '服务器日志级别';

  @override
  String get serverLogsSavingLevel => '正在保存日志级别…';

  @override
  String get serverLogsLevelTrace => '追踪';

  @override
  String get serverLogsLevelDebug => '调试';

  @override
  String get serverLogsLevelInfo => '信息';

  @override
  String get serverLogsLevelWarning => '警告';

  @override
  String get serverLogsFilterAll => '所有级别';

  @override
  String get serverLogsFilterTracePlus => '追踪';

  @override
  String get serverLogsFilterDebugPlus => '调试';

  @override
  String get serverLogsFilterInfoPlus => '信息';

  @override
  String get serverLogsFilterWarningPlus => '警告';

  @override
  String get serverLogsFilterErrorPlus => '错误';

  @override
  String get ebookDownload => '下载';

  @override
  String get ebookDownloaded => '已下载';

  @override
  String get ebookSavedOffline => '已保存供离线阅读';

  @override
  String get ebookRemovedOffline => '已从离线移除';

  @override
  String get ebookOfflineFailed => '无法下载电子书';

  @override
  String get ebookSaveToDevice => '导出电子书';

  @override
  String get ebookSaveToDeviceTitle => '导出电子书？';

  @override
  String get ebookSaveToDeviceBody =>
      '这会在您的下载位置下的 ebooks 文件夹中导出一份电子书文件副本。它不会让这本书在阅读器中离线可用 - 如需离线，请使用“下载”。';

  @override
  String ebookExportedToFolder(Object filename) {
    return '已导出 $filename 到 ebooks 文件夹';
  }

  @override
  String get ebookExportedLabel => '已导出电子书';

  @override
  String get ebookDeleteExportTitle => '删除导出的电子书？';

  @override
  String get ebookDeleteExportBody => '这会删除之前导出的电子书文件副本。此操作无法撤销。';

  @override
  String get ebookDeleteExportConfirm => '删除';

  @override
  String get ebookExportDeleted => '已删除导出的电子书副本';

  @override
  String get downloadLocationStructureNote =>
      '下载的有声书存放在 audiobooks/ 文件夹，导出的电子书副本存放在 ebooks/ 文件夹。';

  @override
  String get readerFormatUnsupported => '阅读器暂不支持打开此电子书格式';

  @override
  String get readerCouldNotOpen => '无法打开此电子书。文件可能已损坏。';

  @override
  String get moreActions => '更多';

  @override
  String get readerChapters => '章节';

  @override
  String get readerAudioChapters => '音频章节';

  @override
  String get readerSettings => '阅读器设置';

  @override
  String get readerBarDisplay => '阅读设置';

  @override
  String get readerFontSize => '字体大小';

  @override
  String get readerLineSpacing => '行距';

  @override
  String get readerTextAlignment => '对齐方式';

  @override
  String get readerAlignJustified => '两端对齐';

  @override
  String get readerAlignLeft => '左对齐';

  @override
  String get readerSideMargins => '侧边距';

  @override
  String get readerTopBottom => '上&下';

  @override
  String get readerPageLayout => '页面布局';

  @override
  String get readerPinTopBar => '始终显示标题和进度条';

  @override
  String get readerPinTopBarHint => '将标题和进度条固定到页面顶部，而不是点击时显示。页面会稍短一些，以免遮挡文字。';

  @override
  String get readerTopBarProgress => '顶部进度条';

  @override
  String get readerTopBarProgressBook => '全书';

  @override
  String get readerTopBarProgressChapter => '章节';

  @override
  String get readerTopBarProgressBoth => '两者';

  @override
  String get readerSectionText => '文字';

  @override
  String get readerSectionPage => '页面';

  @override
  String get readerSectionTopBar => '顶栏与页面';

  @override
  String get readerSectionControls => '控制项';

  @override
  String get readerSectionStats => '统计';

  @override
  String get readerSectionReading => '阅读';

  @override
  String get readerSectionScreen => '屏幕';

  @override
  String get readerParagraphSpacing => '段落间距';

  @override
  String get readerParagraphSpacingBook => '书籍自带';

  @override
  String get readerTapZones => '点按区域';

  @override
  String get readerTapZonesHint => '拖动方块边框调整大小；点按方块可改变其功能，或从一套预设布局开始。';

  @override
  String get readerTapZonesCardTop => '移至顶部';

  @override
  String get readerTapZonesCardBottom => '移至底部';

  @override
  String get readerTapZonesCardHide => '收起卡片';

  @override
  String get readerTapZonesCardShow => '显示卡片';

  @override
  String get readerTapPrev => '上一页';

  @override
  String get readerTapNext => '下一页';

  @override
  String get readerTapMenu => '显示控制项';

  @override
  String get readerTapNothing => '无';

  @override
  String get readerTapKeepMenu => '必须保留一个方块用于显示控制项';

  @override
  String get readerHideControls => '控制项自动隐藏';

  @override
  String get readerHideControlsNever => '从不';

  @override
  String get readerBarNotes => '笔记与划线';

  @override
  String readerHideControlsAfter(int seconds) {
    return '$seconds秒';
  }

  @override
  String get playerDownloadStreamingInstead =>
      '此下载无法直接播放，正在从服务器流式传输。重新下载一次可能解决。';

  @override
  String get readerPageTurn => '翻页效果';

  @override
  String get readerTurnInput => '翻页方式';

  @override
  String get readerTurnInputBoth => '点击和滑动';

  @override
  String get readerTurnInputTap => '点击';

  @override
  String get readerTurnInputSwipe => '滑动';

  @override
  String get readerPageTurnNone => '无';

  @override
  String get readerPageTurnSlide => '滑动';

  @override
  String get readerPageTurnCurl => '仿真';

  @override
  String get readerPageTurnRipple => '波纹';

  @override
  String get readerScrollMode => '滚动模式';

  @override
  String get readerSentenceMode => '句子模式';

  @override
  String get readerSentenceModeHint => '一次只显示一句，点按或滑动继续。适用于所有图书。';

  @override
  String get readerSentencesAtATime => '每次显示句数';

  @override
  String get readerSentenceTransition => '过渡效果';

  @override
  String get readerSentenceTransitionFade => '淡入淡出';

  @override
  String get readerSentenceTransitionBurst => '闪现';

  @override
  String get readerSentenceSpeed => '速度';

  @override
  String get readerSentenceAutoAdvance => '自动推进';

  @override
  String readerSentenceWpmValue(int wpm) {
    return '每分钟 $wpm 词';
  }

  @override
  String get readerSentencePreparing => '正在准备句子';

  @override
  String get readerSentenceEnd => '已读到本书结尾';

  @override
  String get readerScrollModeHint => '向下滚动阅读本书，而不是翻页。适用于所有图书。';

  @override
  String get readerKeepAwake => '保持屏幕常亮';

  @override
  String get readerKeepAwakeHint => '按自己的节奏阅读时避免屏幕超时熄灭。自动滚动和朗读跟随会始终保持屏幕常亮。';

  @override
  String get readerLayoutAuto => '自动';

  @override
  String get readerLayoutSingle => '单页';

  @override
  String get readerLayoutTwoPage => '双页';

  @override
  String get readerTheme => '主题';

  @override
  String get readerFont => '字体';

  @override
  String get readerVolumeNav => '音量键翻页';

  @override
  String get readerVolumeNavOff => '关闭';

  @override
  String get readerVolumeNavNormal => '正常';

  @override
  String get readerVolumeNavMirrored => '镜像';

  @override
  String get readerAutoScroll => '自动滚动';

  @override
  String get readerAutoScrollSubtitle => '下一页从顶部向下覆盖当前页 - 拖动屏幕中央可更改速度，点击可停止';

  @override
  String get readerAutoScrollStarted => '自动滚动已开始';

  @override
  String get readerAutoScrollLook => '自动滚动样式';

  @override
  String get readerAutoScrollLookHint =>
      '滚动遮帘会从上到下将下一页覆盖到当前页。消隐墨迹会按你的阅读速度写入页面并在后方淡出。';

  @override
  String get readerAutoScrollLookBlind => '滚动遮帘';

  @override
  String get readerAutoScrollPaused => '已暂停 - 长按可停止';

  @override
  String get readerAutoScrollResumed => '自动滚动已恢复';

  @override
  String get readerAutoScrollStopped => '自动滚动已关闭';

  @override
  String get readerAutoScrollEndOfBook => '书已读完 - 自动滚动已关闭';

  @override
  String get readerMoreControls => '更多控件';

  @override
  String get readerTuckPlayer => '收起播放器';

  @override
  String get readerShowPlayer => '显示播放器';

  @override
  String get readerSwipeToSkip => '向右或向左滑动播放器可跳转，向上滑动可显示其余控制。';

  @override
  String get readerAutoScrollSleep => '自动滚动睡眠定时';

  @override
  String get readerAutoScrollSleepHint => '一段时间后停止滚动并让屏幕熄灭。';

  @override
  String readerAutoScrollSleepMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String readerAutoScrollSleepLeft(int minutes) {
    return '剩余 $minutes 分钟';
  }

  @override
  String readerAutoScrollSleepIn(int minutes) {
    return '自动滚动将在 $minutes 分钟后停止';
  }

  @override
  String get readerAutoScrollSleepOff => '自动滚动睡眠定时已关闭';

  @override
  String get readerAutoScrollSleepEnded => '睡眠定时到 - 自动滚动已关闭';

  @override
  String get readerDownloadStarted => '开始下载';

  @override
  String get detailChaptersJumpTitle => '跳转到本章节？';

  @override
  String detailChaptersJumpContent(String title) {
    return '播放将跳转到 \"$title\"。';
  }

  @override
  String get detailChaptersJump => '跳转';

  @override
  String detailChaptersFinished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已听完 $count 个章节',
      one: '已听完 1 个章节',
    );
    return '$_temp0';
  }

  @override
  String detailOtherListeners(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 位其他听众',
      one: '1 位其他听众',
      zero: '没有其他听众',
    );
    return '$_temp0';
  }

  @override
  String get seriesUpNext => '接下来';

  @override
  String get seriesJumpToUpNext => '跳到下一部';

  @override
  String get seriesStatsFinished => '已听完';

  @override
  String get seriesStatsListened => '已收听';

  @override
  String get seriesStatsLeft => '剩余';

  @override
  String seriesFinishedOf(int done, int total) {
    return '$done / $total';
  }

  @override
  String get detailSessionsNone => '还没有收听会话';

  @override
  String detailSessionsAll(int count) {
    return '全部 $count 次会话';
  }

  @override
  String get readerVolumeNavWhilePlaying => '音频播放时也生效';

  @override
  String get readerTranslateWith => '翻译方式';

  @override
  String get readerTranslateApp => '本机应用';

  @override
  String get readerTranslateApple => 'iOS 内置';

  @override
  String get readerTranslateWeb => '在浏览器中打开';

  @override
  String get readerTranslateHint => '选中的文字会发送给你选择的翻译服务。';

  @override
  String get readerMoreFonts => '下载更多字体';

  @override
  String get readerFontRemove => '移除下载';

  @override
  String get readerServerFonts => '来自你的服务器';

  @override
  String get readerFontTooLarge => '字体过大，无法在阅读器中使用';

  @override
  String readerFontDownloadFailed(String font) {
    return '无法下载 $font';
  }

  @override
  String get readerAnnotations => '标注';

  @override
  String readerHighlights(int count) {
    return '划线 ($count)';
  }

  @override
  String readerBookmarks(int count) {
    return '书签 ($count)';
  }

  @override
  String get readerNoHighlights => '还没有划线';

  @override
  String readerWords(int count) {
    return '单词（$count）';
  }

  @override
  String get readerHistory => '历史记录';

  @override
  String get sessionReading => '阅读';

  @override
  String get readerHistoryEmpty => '你离开过的页面会列在这里，方便随时返回。';

  @override
  String get readerHistoryClosed => '关闭了本书';

  @override
  String get readerHistoryBeforeJump => '跳转前';

  @override
  String get readerHistoryBeforeSync => '匹配音频前';

  @override
  String get readerLogReading => '在统计中计入阅读时长';

  @override
  String get readerLogReadingHint =>
      '将你在阅读器中的时长记录为一个会话，从而显示在统计中。在 Audiobookshelf 上会计入收听时长。';

  @override
  String get readerNoBookmarks => '还没有书签';

  @override
  String get readerBookmarkDefault => '书签';

  @override
  String get readerNoteTitle => '笔记';

  @override
  String get readerNoteHint => '添加笔记...';

  @override
  String get backupAndSync => '备份和同步';

  @override
  String get backupAndSyncSubtitle => '备份文件并在多设备间同步设置';

  @override
  String get syncSettingsNeedServer => '需要服务器？';

  @override
  String get syncSettingsNeedServerSub =>
      '任何 WebDAV 服务器都可以。Nextcloud 就是一种免费的、可自托管的选择。';

  @override
  String get syncSettingsConnection => '连接';

  @override
  String get syncSettingsConnectionNotSet => '尚未设置';

  @override
  String get syncSettingsBackupFile => '备份文件';

  @override
  String get syncSettingsBackupFilePlain => '将所有内容保存到一个您自行保管的文件中。';

  @override
  String get syncSettingsBackupFileWithSync =>
      '将所有内容保存到一个您自行保管的文件中。包含登录信息，在另一台手机上恢复它也会在那里开启同步。';

  @override
  String get syncSettingsStatusOff => '未在同步';

  @override
  String get syncSettingsStatusProblem => '无法访问您的服务器';

  @override
  String get syncSettings => '在设备之间同步设置';

  @override
  String get syncSettingsExtras => '同时同步';

  @override
  String get syncSettingsIncludeLook => '主题与外观';

  @override
  String get syncSettingsIncludeLookSub => '关闭后保留此设备自己的主题、颜色和卡片背景';

  @override
  String get syncSettingsIncludeRmab => 'ReadMeABook 设置';

  @override
  String get syncSettingsIncludeRmabSub => '将您的 ReadMeABook API 令牌放入同步文件中';

  @override
  String get syncSettingsSubtitle => '通过您自己的 WebDAV 服务器保持设备间设置一致';

  @override
  String get syncSettingsEnable => '同步设置';

  @override
  String get syncSettingsServerUrl => 'WebDAV 文件夹 URL';

  @override
  String get syncSettingsServerUrlHint =>
      'https://cloud.example.com/remote.php/dav/files/you/Absorb';

  @override
  String get syncSettingsUsername => '用户名';

  @override
  String get syncSettingsPassword => '密码';

  @override
  String get syncSettingsHeaders => '自定义请求头（可选）';

  @override
  String get syncSettingsHeadersHint => '每行一个，例如 CF-Access-Client-Id: abc123';

  @override
  String get syncSettingsTest => '测试连接';

  @override
  String get syncSettingsHoldToUpload => '长按立即上传';

  @override
  String get syncSettingsUploadNow => '立即上传';

  @override
  String get syncSettingsDownloadNow => '立即下载';

  @override
  String get syncSettingsOk => '已连接';

  @override
  String get syncSettingsNoRemote => '已连接 - 尚未同步任何内容';

  @override
  String get syncSettingsAuthFailed => '用户名或密码错误';

  @override
  String get syncSettingsNetworkError => '无法访问该地址';

  @override
  String get syncSettingsNotConfigured => '请先填写地址、用户名和密码';

  @override
  String get syncSettingsTooLarge => '您的设置过大，无法同步';

  @override
  String get syncSettingsUploaded => '设置已上传';

  @override
  String get syncSettingsApplied => '已从您的另一台设备更新设置';

  @override
  String syncSettingsAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已从您的另一台设备更新 $count 项设置',
      one: '已从您的另一台设备更新 1 项设置',
    );
    return '$_temp0';
  }

  @override
  String get syncSettingsUpToDate => '已是最新';

  @override
  String syncSettingsLastSynced(String when) {
    return '上次同步于 $when';
  }

  @override
  String get syncSettingsNever => '尚未同步';

  @override
  String navHoldPickTitle(String tab) {
    return '按住 $tab 将…';
  }

  @override
  String get navHoldPickBody => '选择长按此标签页的操作。以后可在设置中更改。';

  @override
  String get navHoldSettingTitle => '标签页长按快捷操作';

  @override
  String get navHoldSettingSubtitle => '长按每个标签页的操作';

  @override
  String get navHoldAskNextTime => '下次询问';

  @override
  String get navHoldNothing => '无';

  @override
  String get navHoldPlayPause => '播放 / 暂停';

  @override
  String get navHoldOfflineMode => '离线模式';

  @override
  String get navHoldOfflineOn => '离线模式已开启';

  @override
  String get navHoldOfflineOff => '离线模式已关闭';

  @override
  String get navHoldMenu => '始终显示菜单';

  @override
  String get navHoldStop => '停止播放';

  @override
  String get navHoldRmabSearch => 'ReadMeABook 搜索';

  @override
  String get navHoldRmabRequests => '我的书籍请求';

  @override
  String get navHoldRmabWeb => 'ReadMeABook 网站';

  @override
  String get navHoldAdd => '添加';

  @override
  String get navHoldMoveLeft => '向左移动';

  @override
  String get navHoldMoveRight => '向右移动';

  @override
  String get navHoldRemoveFromMenu => '从菜单中移除';

  @override
  String get navHoldEditHint => '按住项目可移动或移除';

  @override
  String get navHoldResetMenu => '重置长按菜单项目';

  @override
  String get navHoldMenuReset => '菜单项目已重置';

  @override
  String get bookStatsAction => '收听统计';

  @override
  String get bookStatsYou => '您';

  @override
  String get bookStatsEveryone => '所有人';

  @override
  String get bookStatsListened => '收听时长';

  @override
  String get bookStatsSessions => '会话';

  @override
  String get bookStatsFirst => '首次收听';

  @override
  String get bookStatsLast => '最近收听';

  @override
  String get bookStatsListeners => '已开始收听的人数';

  @override
  String get bookStatsFinishedCount => '已听完的人数';

  @override
  String get bookStatsTotalTime => '所有人的收听时长';

  @override
  String get bookStatsNobody => '还没有人开始收听';

  @override
  String get bookStatsScanning => '正在扫描会话，可能需要一段时间...';

  @override
  String bookStatsScanningCount(int done, int total) {
    return '正在扫描会话，已完成 $done / $total 人...';
  }

  @override
  String bookStatsLastChecked(String when) {
    return '已于 $when 检查';
  }

  @override
  String get activityYourReading => '你的阅读';

  @override
  String get activityYourListening => '你的收听';

  @override
  String activityLastRead(String when) {
    return '上次阅读 $when';
  }

  @override
  String activityLastListened(String when) {
    return '上次收听 $when';
  }

  @override
  String get activityNotStarted => '未开始';

  @override
  String get activityNoReading => '还没有阅读会话';

  @override
  String get activityTime => '时长';

  @override
  String get activityAverage => '平均';

  @override
  String get activityProgress => '进度';

  @override
  String activityReached(String percent) {
    return '已达 $percent';
  }

  @override
  String get readingLogTitle => '阅读记录';

  @override
  String get readingLogTotalTime => '总时长';

  @override
  String get readingLogAverageSession => '平均会话';

  @override
  String get readingLogActiveDays => '活跃天数';

  @override
  String readingLogActiveDaysOf(int active, int total) {
    return '$active / $total 天';
  }

  @override
  String get readingLogPace => '速度';

  @override
  String readingLogPacePerHour(String percent) {
    return '$percent%/小时';
  }

  @override
  String get readingLogLastRead => '最近阅读';

  @override
  String get readingLogStarted => '开始';

  @override
  String get readingLogFinished => '读完';

  @override
  String get readingLogNotSet => '未设置';

  @override
  String readingLogLeftMinutes(int m) {
    return '还需约 $m 分钟读完';
  }

  @override
  String readingLogLeftHours(int h) {
    return '还需约 $h 小时读完';
  }

  @override
  String readingLogLeftHoursMinutes(int h, int m) {
    return '还需约 $h 小时 $m 分钟读完';
  }

  @override
  String get readingLogLeftMax => '还需 99 小时以上才能读完';

  @override
  String readingLogUpOnLastWeek(int percent) {
    return '比上一周多 $percent%';
  }

  @override
  String readingLogDownOnLastWeek(int percent) {
    return '比上一周少 $percent%';
  }

  @override
  String get readingLogNewThisWeek => '本周新增';

  @override
  String get readingLogSameAsLastWeek => '与上一周持平';

  @override
  String get readingLogQuietTwoWeeks => '最近两周没有记录';

  @override
  String get readingLogWhereYouRead => '你在哪里阅读';

  @override
  String get readingLogSourceIos => 'iOS 应用';

  @override
  String get readingLogSourceAndroid => 'Android 应用';

  @override
  String get readingLogChartTitle => '进度随时间变化';

  @override
  String get readingLogChartPosition => '到达的位置';

  @override
  String get readingLogChartMinutes => '分钟';

  @override
  String get readingLogRecords => '记录';

  @override
  String get readingLogLongestSession => '最长会话';

  @override
  String get readingLogBestDay => '单日最高';

  @override
  String get readingLogLongestStreak => '最长连续';

  @override
  String readingLogStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
      one: '1 天',
    );
    return '$_temp0';
  }

  @override
  String get readingLogJumpedBack => '回退';

  @override
  String readingLogJumpedBackTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次',
      one: '1 次',
    );
    return '$_temp0';
  }

  @override
  String get readingLogFirstOpened => '首次打开';

  @override
  String get readingLogAttempts => '开始次数';

  @override
  String readingLogAttempt(int index) {
    return '第 $index 次';
  }

  @override
  String readingLogAttemptBegan(int index) {
    return '第 $index 次开始';
  }

  @override
  String get readingLogOutcomeCompleted => '已完成';

  @override
  String get readingLogOutcomeSkimmed => '略读';

  @override
  String get readingLogOutcomeAbandoned => '已弃读';

  @override
  String get readingLogOutcomeInProgress => '进行中';

  @override
  String readingLogSpanRange(String from, String to) {
    return '$from 至 $to';
  }

  @override
  String readingLogSpanSince(String from) {
    return '自 $from 起';
  }

  @override
  String readingLogSpanEnded(String to) {
    return '结束于 $to';
  }

  @override
  String get readingLogSpanUnknown => '没有记录日期';

  @override
  String readingLogSessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次会话',
      one: '1 次会话',
    );
    return '$_temp0';
  }

  @override
  String readingLogShowing(int shown, int total) {
    return '显示 $shown / 共 $total';
  }

  @override
  String readingLogGapDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天未阅读',
      one: '1 天未阅读',
    );
    return '$_temp0';
  }

  @override
  String get readingLogEmpty => '还没有会话记录';

  @override
  String get readingLogEmptyHint => '你在任何与 BookOrbit 同步的应用或设备上阅读或收听时，会话会显示在这里。';

  @override
  String get readingLogNoMatches => '此范围内没有会话';

  @override
  String get readingLogAllTime => '全部时间';

  @override
  String get readingLogLast30 => '最近 30 天';

  @override
  String get readingLogLast90 => '最近 90 天';

  @override
  String get readingLogThisYear => '今年';

  @override
  String get readingLogAllFormats => '全部格式';

  @override
  String get readingLogSortBy => '排序方式';

  @override
  String get readingLogSortDay => '日期';

  @override
  String get readingLogSortLength => '时长';

  @override
  String get readingLogSortChange => '变化';

  @override
  String get readingLogSortReached => '到达位置';

  @override
  String get readingLogNewestFirst => '最新优先';

  @override
  String get readingLogOldestFirst => '最早优先';

  @override
  String get readingLogMostFirst => '最多优先';

  @override
  String get readingLogLeastFirst => '最少优先';

  @override
  String get readingLogDeleteTitle => '删除这次会话？';

  @override
  String get readingLogDeleteBody => '它会从这本书的阅读记录和你的 BookOrbit 统计中扣除。';

  @override
  String get readingLogDeleteFailed => '无法删除该会话';

  @override
  String get readingLogLoadFailed => '无法加载阅读记录';

  @override
  String get navHoldServerScan => '服务器扫描';

  @override
  String get navHoldScanAll => '扫描所有媒体库';

  @override
  String navHoldScanLibrary(String name) {
    return '扫描 $name';
  }

  @override
  String get navHoldScanStarted => '扫描已开始';

  @override
  String get navHoldScanFailed => '无法开始扫描';

  @override
  String get navHoldAdminLogs => '服务器日志';

  @override
  String navHoldAdminPage(String page) {
    return '管理后台: $page';
  }

  @override
  String get navHoldNothingPlaying => '还没有可播放的内容';

  @override
  String get navHoldReadBook => '阅读当前书籍';

  @override
  String get navHoldBookDetails => '当前书籍详情';

  @override
  String get syncSourceTitle => '同步应保留哪一份副本？';

  @override
  String get syncSourceBody =>
      '此备份开启了设置同步。使用服务器上次同步的内容，还是让此备份作为权威来源？选择此备份将用其覆盖服务器上的同步副本，影响您所有已同步的设备。';

  @override
  String get syncSourceUseServer => '服务器上次同步的内容';

  @override
  String get syncSourceUseBackup => '此备份';

  @override
  String get syncSettingsWhatTravels =>
      '会同步您的偏好设置、每本书的速度、首页布局、收听顺序、笔记和电子书划线。登录信息、下载文件夹、自动下载开关、阅读器外观以及任何尚未发送到服务器的内容仍保留在本设备上。';

  @override
  String get syncSettingsDownloadWarnTitle => '替换此设备的设置？';

  @override
  String get syncSettingsDownloadWarnBody => '同步副本将覆盖此设备上的设置。';

  @override
  String get syncSettingsDownloadWarnConfirm => '替换';

  @override
  String get readerCopied => '已复制到剪贴板';

  @override
  String get dictionaryNotFound => '未找到该词的定义。';

  @override
  String get dictionaryError => '无法访问词典。请检查您的连接。';

  @override
  String get dictionaryRetry => '重试';

  @override
  String get dictionarySearchWeb => '在网络上搜索';

  @override
  String get readerTooltipCopy => '复制';

  @override
  String get readerTooltipSearch => '搜索';

  @override
  String get readerTooltipDefine => '释义';

  @override
  String get readerTooltipTranslate => '翻译';

  @override
  String get readerSearchHint => '搜索本书…';

  @override
  String readerSearchMatches(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个“$query”匹配',
      one: '$count 个“$query”匹配',
    );
    return '$_temp0';
  }

  @override
  String get readerSearchEmpty => '输入一个单词或短语，然后点按搜索。';

  @override
  String readerSearchNoResults(String query) {
    return '没有与“$query”匹配的结果。';
  }

  @override
  String get transcriptionTitle => '转写';

  @override
  String get transcriptionAdvancedSubtitle => '用于转写书签，并在有声书和电子书之间定位';

  @override
  String get transcriptionEnable => '启用转写';

  @override
  String get transcriptionEnableSubtitle =>
      '为书签添加“转写”、为播放器添加“在电子书中查找位置”、为阅读器添加“在有声书中查找”';

  @override
  String get transcriptionDisclaimer =>
      '完全在您的设备上运行，不会上传任何内容。运行时会更耗电并占用处理能力，且只有已下载的书籍才能转写。';

  @override
  String get transcriptionNeedModelHint => '在下方下载模型即可开始转写。';

  @override
  String get transcriptionModelSection => '模型';

  @override
  String get transcriptionModelTiny => '微型';

  @override
  String get transcriptionModelTinyDesc => '最快，准确度较低。约 31 MB。';

  @override
  String get transcriptionModelBase => '基础';

  @override
  String get transcriptionModelBaseDesc => '兼顾速度与准确度的不错选择。约 57 MB。';

  @override
  String get transcriptionModelSmall => '小型';

  @override
  String get transcriptionModelSmallDesc => '较慢但最准确 - 在高性能手机上效果最佳。约 182 MB。';

  @override
  String get transcriptionAutoHint =>
      '下载多个模型后，每次转写任务会在其中自动选择。有电子书的书籍使用最快的模型，因为具体文字本来就取自电子书；没有电子书的则用最准确的 - 而“伴读”保持在小型以下，以便跟上朗读速度。';

  @override
  String get transcriptionDownload => '下载';

  @override
  String get transcriptionDownloadFailed => '下载失败。请检查您的连接后重试。';

  @override
  String get transcribe => '转写';

  @override
  String get transcribing => '正在转写...';

  @override
  String get transcriptionResultTitle => '转写文本';

  @override
  String get transcriptionSaveToNote => '保存到笔记';

  @override
  String get transcriptionSavedToNote => '已保存到书签笔记';

  @override
  String get transcriptionDisabledHint => '请在设置 > 高级中开启书签转写。';

  @override
  String get transcriptionNoModelDownloaded => '请先在设置中下载转写模型。';

  @override
  String get transcriptionNotDownloadedBook => '请先下载此书，再转写其书签。';

  @override
  String get transcriptionNoMetadataMsg => '无法在下载中定位此位置。请尝试重新下载这本书。';

  @override
  String get transcriptionBusyMsg => '已在转写其他内容。请稍等片刻。';

  @override
  String get transcriptionEmptyMsg => '此位置未检测到语音。';

  @override
  String get transcriptionFailedMsg => '无法转写此位置。请重试。';

  @override
  String get transcriptionPlaySnippet => '试听';

  @override
  String get transcriptionPauseSnippet => '暂停';

  @override
  String get transcriptionIntroBody =>
      '这会侦听从书签前开始的一小段音频，并在您的设备上将其转为文字。片段越长耗时越久，且转写并非 100% 准确。完成后文字会保存到书签的笔记中，方便整理或分享。';

  @override
  String get transcriptionUseEbookText => '在可匹配时使用电子书的精确文字';

  @override
  String get lyricsMode => '实时转录';

  @override
  String get lyricsListeningAhead => '正在向前侦听...';

  @override
  String get lyricsFindingWords => '正在打开书籍…';

  @override
  String get lyricsAudioUnreadable => '实时转录已停止：无法加载本书的音频。';

  @override
  String get lyricsNoWords => '无法加载本书的文字';

  @override
  String get cardShowCover => '封面';

  @override
  String get lyricsDisplaySection => '实时转录';

  @override
  String get lyricsFontSize => '行大小';

  @override
  String get readAlongSettingsSubtitle => '所需条件及文字外观';

  @override
  String get readAlongNeedsOne => '伴读需要满足以下条件之一';

  @override
  String get readAlongNeedsThis => '伴读需要满足此条件';

  @override
  String get readAlongNeedsEpub => '朗读版 EPUB';

  @override
  String get readAlongNeedsEpubHint => '书籍中已包含朗读及其时间信息，无需额外设置。';

  @override
  String get readAlongNeedsWhisper => '转写';

  @override
  String get readAlongNeedsWhisperHint => '对于其他有声书，Whisper 会在本设备上边听边写出文字。';

  @override
  String get readAlongWhisperReady => '已就绪';

  @override
  String get readAlongWhisperSetUp => '去设置';

  @override
  String get readAlongOpens => '伴读打开位置';

  @override
  String get readAlongOpensHint => '收听时卡片会用文字代替封面显示；阅读器则打开整本电子书。';

  @override
  String get readAlongOpensCard => '在卡片上';

  @override
  String get readAlongOpensReader => '在阅读器中';

  @override
  String get lyricsBatteryInfo => '实时转录和伴读运作时会更耗电并占用处理能力。在处理器较慢的手机上，行会显示得较慢。';

  @override
  String get lyricsClearCache => '清除转录缓存';

  @override
  String lyricsClearCacheHint(String size) {
    return '已保存 $size 的转录行。已清除的书籍和单集会在您收听时自动重新转录。';
  }

  @override
  String get lyricsClearCacheConfirm => '删除每本书和每个单集保存的转录？它们会在收听时自动重建。';

  @override
  String get lyricsCacheCleared => '转录缓存已清除';

  @override
  String get lyricsIntroBody =>
      '这会稍微超前侦听朗读内容，并在每句话说出的同时显示对应行，全程在您的手机上转写 - 不会有任何内容离开设备。启用后，先等一两秒再按播放，让它追上进度。转录文本会在其提前量就绪后出现，从暂停开始能获得最流畅的效果。运作时会更耗电并占用处理能力。';

  @override
  String lyricsBuildingLead(String percent) {
    return '正在跟上朗读进度... $percent';
  }

  @override
  String lyricsCantKeepUp(String speed) {
    return '无法以 $speed 的速度跟上您收听时的转录速度';
  }

  @override
  String get lyricsTurnOn => '开启';

  @override
  String get readAlong => '伴读';

  @override
  String get readAlongNeedsPlaying => '请先播放此书的有声书';

  @override
  String get narrationListen => '朗读';

  @override
  String get narrationPlayFromHere => '从此处播放';

  @override
  String get narrationPreparing => '正在准备朗读';

  @override
  String get narrationNone => '这本电子书没有可播放的朗读';

  @override
  String get narrationDownloadTitle => '下载后收听';

  @override
  String get narrationDownloadBody =>
      '本书是可自行朗读的 EPUB3。Audiobookshelf 无法流式传输其朗读音频，需先下载才能播放。';

  @override
  String get narrationDownloadStarted => '正在下载朗读。完成后请打开 Absorb。';

  @override
  String get narrationTextBody =>
      '本书的 EPUB 已为音频的每个时刻配好对应文字，因此文本直接取自原书。请选择要添加到书签备注中的内容。';

  @override
  String get narrationTextLoading => '正在从原书提取文字';

  @override
  String get downloadToAbsorb => '下载到 Absorb';

  @override
  String get narrationUpNextTitle => '下载下一本待播';

  @override
  String narrationUpNextBody(String title) {
    return '$title 是你队列中的下一本。它是可自行朗读的 EPUB3，需先下载才能播放。';
  }

  @override
  String narrationQueueStopped(String title) {
    return '在 $title 前停止。下载它以继续播放。';
  }

  @override
  String get transcriptionNeedsDownload => '这需要在手机上保存音频。现在就下载吗？';

  @override
  String get transcriptionDownloadStarted => '正在下载。完成后请重新开启此功能';

  @override
  String get readAlongFollow => '伴读跟随方式';

  @override
  String get syncReadingListening => '保持阅读与收听同步';

  @override
  String get syncReadingListeningHint =>
      '适用于同时有有声书和电子书的图书。停止收听时，电子书跳到你停下的位置；离开阅读器时，有声书跳到你读到的页面。仅向前推进。';

  @override
  String get syncEbookMoved => '电子书已跳到你停止收听的位置';

  @override
  String get syncAudioMoved => '有声书已跳到你停止阅读的位置';

  @override
  String get syncAudioOffer => '点击跳转到你停止阅读的位置';

  @override
  String get syncFindingAudio => '正在有声书中查找你的页面';

  @override
  String get syncFindingEbook => '正在电子书中查找你的位置';

  @override
  String get syncFailed => '同步进度位置失败';

  @override
  String get syncAlreadyTogether => '已是同步状态';

  @override
  String get syncPosition => '同步进度位置';

  @override
  String get readAlongFollowHint => '单词时间由转录时间戳推算得出，因此句内可能会有轻微偏差。';

  @override
  String get readAlongFollowWord => '单词';

  @override
  String get readAlongFollowSentence => '句子';

  @override
  String get readAlongStyle => '高亮样式';

  @override
  String get readAlongStyleHint => '经典样式会在朗读时给文字着色。消隐墨迹会在朗读时将文字写到页面上并在后方淡出';

  @override
  String get readAlongStyleClassic => '经典';

  @override
  String get readAlongStyleInk => '消隐墨迹';

  @override
  String get readAlongAsReading => '将伴读计入阅读时间';

  @override
  String get readAlongAsReadingHint => '关闭后，伴读时间会统计为收听时间。';

  @override
  String get readAlongColor => '伴读颜色';

  @override
  String get readAlongLost => '找不到页面上的朗读内容';

  @override
  String get readAlongBackToNarration => '返回朗读';

  @override
  String get findInEbook => '在电子书中查找';

  @override
  String get findInEbookSearching => '正在电子书中查找此位置...';

  @override
  String get findInEbookNotFound => '无法在电子书中找到此位置。';

  @override
  String get findInEbookNeedsEpub => '“在电子书中查找”需要 EPUB 格式的电子书。';

  @override
  String get findInEbookNoEbook => '这本书没有电子书。';

  @override
  String get findInAudiobook => '在有声书中查找';

  @override
  String get findInAudiobookSearching => '正在有声书中查找此位置...';

  @override
  String get findInAudiobookStillSearching => '仍在音频中搜索此位置...';

  @override
  String get findInAudiobookSearchingLong => '章节较长，仍在搜索中。可能需要一两分钟...';

  @override
  String get findInAudiobookNotFound => '无法在音频中找到此位置。';

  @override
  String get transcriptionWhisperInfo =>
      '转写由 Whisper 提供支持，这是一种开放语音识别模型，会侦听朗读内容并写出文字 - 一切都在本设备上完成。';

  @override
  String get transcriptionWhisperLearnMore => '了解关于 Whisper 的更多信息';

  @override
  String get findInAudiobookIntroBody =>
      '这会侦听您正在阅读位置附近的有声书内容，并在您的设备上将其与此段落进行匹配。可能需要最多一分钟。如果无法可靠找到该位置，则不会发生任何跳转。';

  @override
  String get findInAudiobookAfterLabel => '找到位置后';

  @override
  String get findInAudiobookStay => '继续阅读';

  @override
  String get findInAudiobookGoPlayer => '打开播放器';

  @override
  String get findInAudiobookPlaying => '正在有声书中播放此段落';

  @override
  String get recentSeries => '最近系列';

  @override
  String get newestAuthors => '最新作者';

  @override
  String get timeRemainingLessThanMinute => '剩余不足1分钟';

  @override
  String timeRemaining(String duration) {
    return '剩余 $duration';
  }

  @override
  String get historyEventResumed => '继续播放';

  @override
  String historyEventResumedDetail(String detail) {
    return '继续播放（$detail）';
  }

  @override
  String get historyEventPaused => '暂停';

  @override
  String historyEventPausedDetail(String detail) {
    return '暂停（$detail）';
  }

  @override
  String get historyEventSeeked => '跳转';

  @override
  String historyEventSeekedDetail(String detail) {
    return '跳转到 $detail';
  }

  @override
  String get historyEventSyncLocal => '保存到本地';

  @override
  String get historyEventSyncServer => '同步到服务器';

  @override
  String get historyEventAutoRewound => '自动回退';

  @override
  String historyEventAutoRewoundDetail(String detail) {
    return '自动回退 $detail';
  }

  @override
  String get historyEventSkipForward => '快进';

  @override
  String historyEventSkipForwardDetail(String detail) {
    return '快进 $detail';
  }

  @override
  String get historyEventSkipBack => '快退';

  @override
  String historyEventSkipBackDetail(String detail) {
    return '快退 $detail';
  }

  @override
  String get historyEventSpeedChanged => '语速已调整';

  @override
  String historyEventSpeedSetTo(String detail) {
    return '语速 $detail';
  }

  @override
  String get historyEventBookFinished => '整本听完';

  @override
  String get historyEventSessionStarted => '播放会话开始';

  @override
  String historyEventSessionStartedDetail(String detail) {
    return '播放会话开始（$detail）';
  }

  @override
  String get historyEventSessionEnded => '播放会话结束';

  @override
  String historyEventSessionEndedDetail(String detail) {
    return '播放会话结束（$detail）';
  }

  @override
  String get historyEventMediaButton => '媒体按钮';

  @override
  String historyEventMediaButtonDetail(String detail) {
    return '媒体按钮: $detail';
  }

  @override
  String historyEventRebuiltPlay(String reason) {
    return '已重建播放（$reason）';
  }

  @override
  String historyEventRebuiltPlayDetail(String base, String reason) {
    return '已重建播放（$base；$reason）';
  }

  @override
  String historySeconds(String value) {
    return '$value秒';
  }

  @override
  String historyMinutes(String value) {
    return '$value分钟';
  }

  @override
  String historySpeed(String value) {
    return '$value倍速';
  }

  @override
  String get historyDetailStream => '流式播放';

  @override
  String get historyDetailStreamHotSwap => '流式切为本地播放';

  @override
  String get historyDetailSwitchedToLocal => '已切换到本地播放';

  @override
  String get historyDetailNextChapter => '跳到下一章';

  @override
  String get historyDetailPrevChapter => '跳到上一章';

  @override
  String get historyDetailNextChapterToEnd => '跳到书尾';

  @override
  String historyDetailNextChapterToIntroSkip(String position) {
    return '跳到下一章 $position（跳过片头）';
  }

  @override
  String historyDetailPrevChapterToIntroSkip(String position) {
    return '跳到上一章 $position（跳过片头）';
  }

  @override
  String get historyDetailSkipChapterIntro => '跳过章节片头';

  @override
  String get historyDetailSkipChapterOutro => '跳过章节片尾';

  @override
  String get historyDetailSkipToEnd => '跳到结尾';

  @override
  String get historyDetailSnapToChapterStart => '回到本章开头';

  @override
  String get historyDetailSessionStart => '会话开始';

  @override
  String get historyDetailSleepTimer => '睡眠定时器';

  @override
  String get historyDetailPlayAutoResumedInterruption => '中断后自动恢复播放';

  @override
  String get historyDetailPlayPageKey => '翻页键';

  @override
  String get historyDetailPlayReadAlongStopped => '跟读已停止';

  @override
  String get historyDetailPlayReadAlongReady => '跟读已就绪';

  @override
  String get historyDetailPauseOffline => '离线暂停';

  @override
  String get historyDetailPauseSpuriousBlocked => '已拦截误报的播放完成';

  @override
  String get historyDetailPauseIosPrematureBlocked => '已拦截 iOS 提前结束误报';

  @override
  String get historyDetailPrevChapterDirect => '跳转到上一章（直跳）';

  @override
  String historyDetailPrevChapterDirectToIntroSkip(String position) {
    return '跳转到上一章（直跳）$position（跳过片头）';
  }

  @override
  String historyDetailChapterToIntroSkip(String chapter, String position) {
    return '跳到$chapter $position（跳过片头）';
  }

  @override
  String get historyDetailEngineAnchoredSnap => '回到本章开头（引擎锚定）';

  @override
  String historyDetailEngineAnchoredAmount(String amount) {
    return '$amount（引擎锚定）';
  }

  @override
  String get historyDetailCrossToNextChapterIntroSkip => '跳到下一章（应用片头跳过）';

  @override
  String get historyDetailPlayChapterJumpFromPaused => '暂停中跳转章节';

  @override
  String get historyDetailPlayRequestedWhileLoading => '加载中请求播放';

  @override
  String get historyDetailPauseDownloadBoundary => '已到下载边界';

  @override
  String historyDetailRestartDownloadBoundary(String chapter) {
    return '从$chapter重新开始（下载边界）';
  }

  @override
  String historyDetailAdoptedServerPosition(String position) {
    return '恢复前采用服务器位置 $position';
  }

  @override
  String get historyDetailPrewarmUnused => '预热的会话未使用';

  @override
  String get historyDetailRebuildSeekResume => '恢复时的定位未完成';

  @override
  String get historyDetailRebuildPlayerFailed => '暂停期间播放器失效';

  @override
  String get historyDetailLocalHotSwap => '本地热切换';

  @override
  String get historyDetailLocalSession => '本地会话';

  @override
  String get historyDetailRefresh => '刷新';

  @override
  String get historyDetailRecovery => '恢复会话';

  @override
  String get historyDetailStallRecovery => '卡顿恢复';

  @override
  String get historyDetailDeadSource => '数据源失效';

  @override
  String get historyDetailDirectFile => '直接文件播放';

  @override
  String get historyDetailBookFinished => '本书已播完';

  @override
  String get historyDetailLocalBookFinished => '本地文件已播完';

  @override
  String get historyDetailPauseTimeout => '暂停超时';

  @override
  String get historyDetailStop => '停止';

  @override
  String get historyDetailSeekSleepRewindUndone => '撤销睡眠回退';

  @override
  String historyDetailRewindAtSpeed(
    String base,
    String adjusted,
    String speed,
  ) {
    return '$base（$speed，对应 $adjusted）';
  }

  @override
  String historyDetailRewindSessionStart(String base) {
    return '$base（会话开始）';
  }

  @override
  String historyDetailRewindSessionStartAtSpeed(
    String base,
    String adjusted,
    String speed,
  ) {
    return '$base（$speed，对应 $adjusted，会话开始）';
  }

  @override
  String historyDetailRewindSleepTimer(String base) {
    return '$base（睡眠定时器）';
  }

  @override
  String historyDetailSkipForwardAtSpeed(
    String seconds,
    String adjusted,
    String speed,
  ) {
    return '$seconds（$speed，对应 $adjusted）';
  }

  @override
  String historyDetailSkipBackwardAtSpeed(
    String seconds,
    String adjusted,
    String speed,
  ) {
    return '$seconds（$speed，对应 $adjusted）';
  }

  @override
  String get playerErrorConnect => '连接不上服务器，请检查网络后重试';

  @override
  String get playerErrorNoAudio => '没有找到音频文件，服务器上可能已缺失这本书';

  @override
  String get playerErrorInit => '无法开始播放';

  @override
  String get playerErrorNotDownloadedOffline => '这本书还没下载，而且当前处于离线状态';

  @override
  String get playerErrorDownloadsMissing => '下载的文件不见了，请重新下载';

  @override
  String get playerErrorTranscodeStart => '无法开始转码播放';

  @override
  String get playerErrorTranscodeNoAudio => '转码后的会话里没有音频文件';

  @override
  String playerErrorGeneric(String error) {
    return '播放失败：$error';
  }

  @override
  String get catchUpAudioAhead => '有声书进度更靠前，点按跳过去。';

  @override
  String get catchUpPageAhead => '当前页比有声书进度靠前，点按让有声书跳到这里。';

  @override
  String get readerShortcutButton => '快捷按钮';

  @override
  String get keepScreenOn => '保持屏幕常亮';

  @override
  String get keepScreenOnActive => '屏幕保持常亮';

  @override
  String get keepScreenOnUntilClosed => '屏幕保持常亮，直到你关闭应用';

  @override
  String get keepScreenOnOff => '屏幕可以再次熄灭';

  @override
  String get keepScreenOnOffUntilRestart => '本次运行内已关闭，重启应用后恢复；设置中的开关仍为开启';

  @override
  String get keepScreenOnPlayer => '在播放器中保持屏幕常亮';

  @override
  String get keepScreenOnPlayerSubtitle => '播放器打开时屏幕保持常亮';

  @override
  String get keepScreenOnCarMode => '在车载模式中保持屏幕常亮';

  @override
  String get keepScreenOnCarModeSubtitle => '车载模式打开时屏幕保持常亮';

  @override
  String get loginServerType => '服务器类型';

  @override
  String get authBookOrbitDefaultPassword =>
      '该账户仍在使用默认密码。请先在 BookOrbit 中修改密码，再重新登录。';

  @override
  String get authBookOrbitPasswordOff => '此服务器已关闭密码登录。请使用魔法链接或单点登录。';

  @override
  String get authServerIsBookOrbit =>
      '这是一台 BookOrbit 服务器，请在服务器地址上方选择“BookOrbit”。';

  @override
  String get authServerIsAudiobookshelf =>
      '这是一台 Audiobookshelf 服务器，请在服务器地址上方选择“Audiobookshelf”。';

  @override
  String get castNotAvailableBookOrbit => 'BookOrbit 服务器不支持投屏';

  @override
  String get loginMagicLink => '魔法链接';

  @override
  String get loginMagicLinkDescription => '使用 BookOrbit 魔法链接登录，无需密码。';

  @override
  String get collectionPublicTitle => '公开';

  @override
  String get collectionPublicSubtitle => '此服务器上的所有用户都能看到此收藏';

  @override
  String loginSignInWithProvider(String provider) {
    return '使用 $provider 登录';
  }

  @override
  String get loginSignInWithSso => '使用单点登录(SSO)';

  @override
  String get loginChooseSsoProvider => '选择登录方式';

  @override
  String get loginRedirectUriBookOrbit =>
      '重定向 URI: bookorbit://oauth2-callback';

  @override
  String get readStatusTitle => '阅读状态';

  @override
  String get readStatusHint => 'BookOrbit 会保留你在此选择的状态，直到你再次修改。';

  @override
  String get readStatusUnread => '未读';

  @override
  String get readStatusWantToRead => '想读';

  @override
  String get readStatusReading => '在读';

  @override
  String get readStatusOnHold => '搁置';

  @override
  String get readStatusRereading => '重读';

  @override
  String get readStatusRead => '已读';

  @override
  String get readStatusSkimmed => '略读';

  @override
  String get readStatusAbandoned => '弃读';

  @override
  String get personalNoteTitle => '你的笔记';

  @override
  String get personalNoteAdd => '添加私人笔记';

  @override
  String get personalNoteHint => '只有你自己能看到这条笔记。';

  @override
  String get moreLikeThis => '更多类似';

  @override
  String get coverSlotAudiobook => '有声书封面';

  @override
  String get coverSlotBook => '图书封面';

  @override
  String get cardButtonShape => '按钮形状';

  @override
  String get cardButtonShapeSubtitle => '网格中的宽胶囊、下方带名称的圆形按钮，或一排图标按钮';

  @override
  String get cardButtonShapePills => '胶囊';

  @override
  String get cardButtonShapeRound => '圆形';

  @override
  String get cardButtonShapeBar => '条形';

  @override
  String get cardButtonFill => '按钮背景';

  @override
  String get cardButtonFillSubtitle => '播放卡片上按钮的填充方式';

  @override
  String get cardButtonFillClear => '透明';

  @override
  String get cardButtonFillSubtle => '淡色';

  @override
  String get cardButtonFillSolid => '纯色';

  @override
  String get signedOutTapToSignIn => '已退出登录，点按重新登录。';

  @override
  String get authSignedOutKeepListening => '你已退出登录。已下载的内容仍可播放。点按红色云朵重新登录。';

  @override
  String signedOutSyncNote(String username, String server) {
    return '退出登录期间收听的内容会保存在本机，重新以 $username 在 $server 登录后会同步过去。用该账号的任意方式登录都可以。';
  }

  @override
  String get comicReadingDirection => '阅读方向';

  @override
  String comicPageNumber(int page) {
    return '第 $page 页';
  }

  @override
  String get comicBookmarkRemoveFailed => '无法从服务器移除书签。请在联网时重试。';

  @override
  String get comicLeftToRight => '从左到右';

  @override
  String get comicRightToLeft => '从右到左（漫画）';

  @override
  String get readerDirection => '方向';

  @override
  String get comicNeedsConnection => '该漫画会从你的服务器逐页加载，因此需要连接网络。';

  @override
  String get comicNoPages => '这本漫画中没有找到页面。';

  @override
  String get coverProviderBest => '最佳';

  @override
  String get coverProviderAll => '全部';

  @override
  String get clipPreviewEnding => '预览结尾';

  @override
  String get batchReplaceCovers => '替换封面';

  @override
  String get batchReplaceDetails => '替换详情';

  @override
  String get libCronInvalid => '保存前请输入五位 cron 表达式。';

  @override
  String get sectionSchedule => '计划任务';

  @override
  String get sectionTools => '工具';

  @override
  String get detailsSectionDesc => '设置书库名称、媒体类型、提供方、图标与文件夹。';

  @override
  String get settingsSectionDesc => '控制封面显示、匹配、完成标记与书库行为。';

  @override
  String get watcherDisabledGloballyNote => '文件夹监听已在服务器扫描器设置中全局关闭。';

  @override
  String get markFinishedTitle => '标记完成';

  @override
  String get completionRule => '完成规则';

  @override
  String get srcIgnored => '已忽略';

  @override
  String get srcHighestPriority => '最高优先级';

  @override
  String get srcLowestPriority => '最低优先级';

  @override
  String get moveUp => '上移';

  @override
  String get moveDown => '下移';

  @override
  String get disabledSourceNote => '禁用的来源在扫描器读取元数据时将被忽略。';

  @override
  String get srcFolderStructure => '文件夹结构';

  @override
  String get srcAudioOrEbookMeta => '音频文件元数据或电子书元数据';

  @override
  String get srcAudioMeta => '音频文件元数据';

  @override
  String get srcNfoFile => 'NFO 文件';

  @override
  String get srcTxtFiles => 'desc.txt 与 reader.txt 文件';

  @override
  String get srcOpfFile => 'OPF 文件';

  @override
  String get srcAbsMetadata => 'Audiobookshelf 元数据文件';

  @override
  String get scheduleSectionDesc => '按周期自动执行书库扫描。';

  @override
  String get advancedCron => '高级 cron';

  @override
  String get timeLabel => '时间';

  @override
  String get cronFormatHint => '分  时  日  月  星期';

  @override
  String get toolsSectionDesc => '清理本书库中生成的附属元数据文件。';

  @override
  String get removeJsonDesc => '删除书库条目文件夹中的所有 metadata.json 文件。';

  @override
  String get removeAbsDesc => '删除书库条目文件夹中的所有 metadata.abs 文件。';

  @override
  String srcPriorityN(int n) {
    return '优先级 $n';
  }

  @override
  String scheduleMinuteLabel(int minute) {
    return '分钟 $minute';
  }

  @override
  String removeMetadataConfirm(String filename) {
    return '是否删除所有 $filename 文件？';
  }

  @override
  String removeMetadataBody(String filename) {
    return '此操作将从本书库的每个条目文件夹中永久删除 $filename，媒体文件不会被改动。';
  }

  @override
  String removeMetadataFailed(String filename) {
    return '无法删除 $filename 文件。';
  }

  @override
  String removeMetadataNone(String filename) {
    return '未找到 $filename 文件。';
  }

  @override
  String removeMetadataPartial(int found, String filename) {
    return '找到 $found 个 $filename 文件，但均无法删除。';
  }

  @override
  String removeMetadataDone(int removed, int found, String filename) {
    return '已删除 $removed / $found 个 $filename 文件。';
  }

  @override
  String removeMetadataBtn(String extension) {
    return '删除 metadata.$extension';
  }

  @override
  String get scannerSectionDesc => '选择使用哪些元数据来源，按优先级从高到低拖动排序。';

  @override
  String get bookFinishReminder => '播完设置';

  @override
  String get bookFinishReminderSubtitle => '播完后的提醒方式与收尾行为';

  @override
  String get bookFinishChime => '提示音';

  @override
  String get bookFinishVoice => '语音';

  @override
  String get bookFinishVibrate => '振动';

  @override
  String get bookFinishReminderOnAutoAdvance => '连播时也提醒';

  @override
  String get bookFinishReminderOnAutoAdvanceSubtitle => '自动切到下一本前同样提醒';

  @override
  String get bookFinishModeLabel => '播完提醒';

  @override
  String get bookFinishModeOff => '无声';

  @override
  String get bookFinishActionLabel => '播完动作';

  @override
  String get bookFinishActionClear => '移除';

  @override
  String get bookFinishActionHold => '停留';

  @override
  String get bookFinishActionReplay => '重播';

  @override
  String get boAdminTitle => '服务器管理员';

  @override
  String get boAdminSubtitle => '这台 BookOrbit 服务器上的用户与媒体库';

  @override
  String get boAdminUsers => '用户';

  @override
  String get boAdminLibraries => '媒体库';

  @override
  String boAdminUserCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
      one: '1 人',
    );
    return '$_temp0';
  }

  @override
  String boAdminLibraryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个媒体库',
      one: '1 个媒体库',
    );
    return '$_temp0';
  }

  @override
  String get boAdminSaved => '已保存';

  @override
  String get boAdminFailed => '操作未成功，请重试。';

  @override
  String get boAdminOffline => '无法连接到服务器。';

  @override
  String get boUsersSearch => '搜索用户';

  @override
  String get boUsersNone => '这里没有用户';

  @override
  String get boUsersFilterAll => '全部';

  @override
  String get boUsersFilterAdmins => '管理员';

  @override
  String get boUsersFilterActive => '已启用';

  @override
  String get boUsersFilterInactive => '未启用';

  @override
  String get boUsersFilterAttention => '需要处理';

  @override
  String get boUserBadgeAdmin => '管理员';

  @override
  String get boUserBadgeInactive => '未启用';

  @override
  String get boUserBadgeLocked => '已锁定';

  @override
  String get boUserBadgeNoPassword => '尚未设置密码';

  @override
  String boUserLastActive(String date) {
    return '最近活动 $date';
  }

  @override
  String get boUserNeverSignedIn => '从未登录';

  @override
  String get boUserNew => '新建用户';

  @override
  String get boUserCreate => '创建';

  @override
  String get boUserUsername => '用户名';

  @override
  String get boUserUsernameHint => '至少 3 个字符，创建后无法更改。';

  @override
  String get boUserName => '名称';

  @override
  String get boUserEmail => '邮箱';

  @override
  String get boUserEmailInvalid => '请输入有效的邮箱地址';

  @override
  String get boUserActive => '已启用';

  @override
  String get boUserActiveSubtitle => '未启用的用户无法登录';

  @override
  String get boUserAdmin => '管理员';

  @override
  String get boUserAdminSubtitle => '对服务器上的所有内容拥有完全访问权';

  @override
  String get boUserAdminHasAll => '管理员拥有全部权限，可以看到所有媒体库。';

  @override
  String get boUserPermissions => '权限';

  @override
  String get boUserPresetNone => '无';

  @override
  String get boUserPresetStandard => '标准';

  @override
  String get boUserPresetEverything => '全部';

  @override
  String get boUserLibraries => '媒体库';

  @override
  String get boUserLibrariesHint => '此人可以查看的媒体库。';

  @override
  String get boUserPasswordLink => '发送密码链接';

  @override
  String get boUserPasswordLinkSubtitle => '用于设置新密码的链接';

  @override
  String get boUserExternal => '该用户通过单点登录，密码在那里管理。';

  @override
  String get boUserUnlock => '解锁账号';

  @override
  String get boUserUnlocked => '账号已解锁';

  @override
  String get boUserDelete => '删除用户';

  @override
  String boUserDeleteTitle(String name) {
    return '删除「$name」？';
  }

  @override
  String get boUserDeleteBody => '该账号及其在此服务器上的所有内容都会被移除。此操作无法撤销。';

  @override
  String get boUserDeleted => '用户已删除';

  @override
  String get boUserLinkTitle => '密码链接';

  @override
  String boUserLinkBody(String name) {
    return '将此链接分享给 $name，用于设置密码，有效期 15 分钟。';
  }

  @override
  String boUserLinkBodyUntil(String name, String time) {
    return '将此链接分享给 $name。对方可借此设置密码，有效期至 $time。';
  }

  @override
  String get boPasswordRules => '至少 8 个字符，并包含大写字母、小写字母和数字。';

  @override
  String get boSetPasswordTitle => '设置你的密码';

  @override
  String get boSetPasswordSubmit => '设置密码并登录';

  @override
  String boSetPasswordLinkBody(String username, String server) {
    return '为 $server 上的 $username 设置密码。';
  }

  @override
  String boSetPasswordLinkBodyNoName(String server) {
    return '为你在 $server 上的账号设置密码。';
  }

  @override
  String get boSetPasswordStartingBody => '此账号仍在使用创建时分配的密码。请设置一个新密码以完成登录。';

  @override
  String get boSetPasswordTrust => '仅在你信任链接发送者时继续。';

  @override
  String get boPasswordLinkExpired => '此链接已过期或已被使用。请向你的服务器管理员索取新链接。';

  @override
  String boPasswordSetSignInFailed(String error) {
    return '密码已设置，但登录失败：$error';
  }

  @override
  String get boChangePasswordSubtitle => '更新你的 BookOrbit 密码';

  @override
  String get boPasswordChangeEffect => '修改密码会退出你其他的 BookOrbit 会话。这台设备保持登录。';

  @override
  String get boPasswordChanged => '密码已修改，其他已登录的设备已退出。';

  @override
  String boPasswordShareDescription(String username) {
    return '发送此链接，或让 $username 扫描二维码，即可设置密码并登录 Absorb。链接有效期 15 分钟。';
  }

  @override
  String boPasswordShareDescriptionUntil(String username, String time) {
    return '发送此链接或让 $username 扫描二维码来设置密码并登录 Absorb。有效期至 $time。';
  }

  @override
  String boPasswordShareWarning(String username) {
    return '在链接被使用或过期之前，任何拿到它的人都能为 $username 设置密码。';
  }

  @override
  String get setupLinkCopyWebLink => '复制网页链接';

  @override
  String get boUserLinkCopy => '复制链接';

  @override
  String get boUserLinkCopied => '链接已复制';

  @override
  String get boUserLinkShare => '分享';

  @override
  String get boUserNoLink => '用户已添加，但服务器没有返回密码链接。请在其页面发送一个。';

  @override
  String get boPermGroupLibrary => '媒体库与书籍';

  @override
  String get boPermGroupRequests => '求书';

  @override
  String get boPermGroupDevices => '设备';

  @override
  String get boPermGroupIntegrations => '阅读集成';

  @override
  String get boPermGroupDock => 'Book Dock';

  @override
  String get boPermGroupEmail => '邮件与通知';

  @override
  String get boPermGroupAdmin => '管理';

  @override
  String get boPermLibraryDownload => '下载书籍';

  @override
  String get boPermLibraryUpload => '上传书籍';

  @override
  String get boPermLibraryEditMetadata => '编辑元数据';

  @override
  String get boPermLibraryDeleteBooks => '删除书籍';

  @override
  String get boPermBookRequestAccess => '提交求书';

  @override
  String get boPermBookRequestAutoApprove => '求书自动通过';

  @override
  String get boPermBookRequestSelfFulfill => '直接下载所求书籍';

  @override
  String get boPermManageBookRequests => '管理求书';

  @override
  String get boPermKoboSync => 'Kobo 同步';

  @override
  String get boPermKoreaderSync => 'KOReader 同步';

  @override
  String get boPermOpdsAccess => 'OPDS 访问';

  @override
  String get boPermHardcoverSync => 'Hardcover 同步';

  @override
  String get boPermReadwiseSync => 'Readwise 同步';

  @override
  String get boPermStorygraphSync => 'StoryGraph 同步';

  @override
  String get boPermBookDockAccess => '使用 Book Dock';

  @override
  String get boPermManageBookDock => '管理 Book Dock';

  @override
  String get boPermEmailSend => '通过邮件发送书籍';

  @override
  String get boPermNotificationAccess => '通知';

  @override
  String get boPermManageEmail => '管理邮件';

  @override
  String get boPermManageLibraries => '管理媒体库';

  @override
  String get boPermManageMetadataConfig => '元数据设置';

  @override
  String get boPermManageIcons => '管理图标';

  @override
  String get boPermManageUsers => '管理用户';

  @override
  String get boPermViewUserActivity => '查看用户活动';

  @override
  String get boPermViewAuditLog => '查看审计日志';

  @override
  String get boPermManageAppSettings => '应用设置';

  @override
  String get boLibsNone => '还没有媒体库';

  @override
  String boLibBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get boLibScanNow => '立即扫描';

  @override
  String get boLibScanStarted => '扫描已开始';

  @override
  String get boLibScanning => '扫描中';

  @override
  String boLibLastScan(String date, int added, int updated, int missing) {
    return '$date 扫描：新增 $added，更新 $updated，缺失 $missing';
  }

  @override
  String get boLibScanFailed => '上次扫描失败';

  @override
  String get boLibNeverScanned => '尚未扫描';

  @override
  String get boLibNew => '新建媒体库';

  @override
  String get boLibName => '名称';

  @override
  String get boLibNeedName => '请填写媒体库名称';

  @override
  String get boLibIcon => '图标';

  @override
  String get boLibFolders => '文件夹';

  @override
  String get boLibFoldersHint => '服务器上存放该媒体库书籍的文件夹。';

  @override
  String get boLibNeedFolder => '请至少添加一个文件夹';

  @override
  String get boLibAddFolder => '添加文件夹';

  @override
  String boLibFolderFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
      one: '1 个文件',
    );
    return '$_temp0';
  }

  @override
  String boLibFolderInUse(String library) {
    return '已属于「$library」';
  }

  @override
  String get boLibFolderUnreadable => '服务器无法读取此文件夹';

  @override
  String get boLibFolderRescan => '更改文件夹会重新扫描该媒体库。';

  @override
  String get boLibOrganization => '书籍的存放形式';

  @override
  String get boLibPerFolder => '每个文件夹一本书';

  @override
  String get boLibPerFile => '每个文件一本书';

  @override
  String get boLibOrganizationFixed => '媒体库创建后无法更改此项。';

  @override
  String get boLibWatch => '监测变化';

  @override
  String get boLibWatchSubtitle => '新文件和改动的文件一出现就收录';

  @override
  String get boLibSchedule => '定时扫描';

  @override
  String get boLibScheduleOff => '关闭';

  @override
  String get boLibScheduleDaily => '每天';

  @override
  String get boLibScheduleWeekly => '每周';

  @override
  String boLibScheduleCustom(String cron) {
    return '自定义（$cron）';
  }

  @override
  String get boLibScheduleHint => '按服务器时间凌晨 3 点运行。';

  @override
  String get boLibCovers => '封面比例';

  @override
  String get boLibCoverBook => '书籍 (2:3)';

  @override
  String get boLibCoverSquare => '方形 (1:1)';

  @override
  String get boLibAccess => '谁可以查看';

  @override
  String get boLibAccessHint => '管理员可以看到全部媒体库，其他用户需要在此授予访问权限。';

  @override
  String get boLibAccessNone => '目前仅管理员可见';

  @override
  String get boLibAccessAdd => '添加用户';

  @override
  String get boLibAccessEveryoneHas => '所有人已拥有访问权限';

  @override
  String get boLibLevelViewer => '查看者';

  @override
  String get boLibLevelEditor => '编辑者';

  @override
  String get boLibLevelOwner => '拥有者';

  @override
  String get boLibAccessRemove => '移除访问权限';

  @override
  String get boLibDelete => '删除媒体库';

  @override
  String boLibDeleteTitle(String name) {
    return '删除「$name」？';
  }

  @override
  String get boLibDeleteBody =>
      '该媒体库将从 BookOrbit 移除，书中进度和高亮也会一并删除。服务器上的文件保持原位。';

  @override
  String get boLibDeleted => '媒体库已删除';

  @override
  String get boFolderPickTitle => '选择一个文件夹';

  @override
  String get boFolderUseThis => '使用此文件夹';

  @override
  String get boFolderEmpty => '里面没有文件夹';

  @override
  String get statsTotalTime => '总时长';

  @override
  String get statsTotalReadingTime => '总阅读时长';

  @override
  String statsDaysOfTime(String days) {
    return '相当于 $days 天';
  }

  @override
  String statsHoursOfTime(String hours) {
    return '相当于 $hours 小时';
  }

  @override
  String get statsMediaAll => '全部';

  @override
  String get statsMediaListening => '收听';

  @override
  String get statsMediaReading => '阅读';

  @override
  String statsZoneMismatch(String server, String phone) {
    return 'BookOrbit 按 $server 计算你的日期，但本机时区是 $phone。一天中较晚的记录可能被算到错误的一天。';
  }

  @override
  String statsZoneUse(String zone) {
    return '使用 $zone';
  }

  @override
  String statsZoneSaved(String zone) {
    return 'BookOrbit 已改用 $zone。较早日期的统计需要几分钟重新计算。';
  }

  @override
  String get statsZoneFailed => '无法在 BookOrbit 上更改时区';

  @override
  String get statsTimeOfDay => '时段';

  @override
  String statsBusiestAround(String time) {
    return '$time 左右最活跃';
  }

  @override
  String get statsFinishedByMonth => '按月统计读完的书';

  @override
  String statsFinishedLast12(int count) {
    return '最近 12 个月读完 $count 本';
  }

  @override
  String get statsWhereTitle => '你在哪里收听和阅读';

  @override
  String get statsLast12Months => '最近 12 个月';

  @override
  String get statsHabits => '习惯';

  @override
  String get statsTypicalSession => '典型会话';

  @override
  String get statsProgressPerSession => '每次会话推进';

  @override
  String get statsTimeToFinish => '读完所需时间';

  @override
  String statsDayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
      one: '1 天',
    );
    return '$_temp0';
  }

  @override
  String get statsBooksStarted => '已开始的书籍';

  @override
  String get statsBooksInProgress => '进行中';

  @override
  String get statsAverageProgress => '平均进度';

  @override
  String get statsTopBooks => '热门书籍';

  @override
  String get statsYearRead => '阅读';

  @override
  String boNotificationsUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条未读',
      one: '1 条未读',
      zero: '无新内容',
    );
    return '$_temp0';
  }

  @override
  String get boNotificationsMarkAllRead => '全部标记为已读';

  @override
  String get boNotificationsClearAll => '清除全部';

  @override
  String get boNotificationsClearTitle => '清除所有通知？';

  @override
  String get boNotificationsClearBody => '这会移除你 BookOrbit 账号中的所有通知。';

  @override
  String get boNotificationsEmpty => '还没有通知';

  @override
  String get boNotificationsLoadFailed => '无法加载通知';

  @override
  String get boNotificationsUpdateFailed => '无法在 BookOrbit 上更新通知';

  @override
  String boNotificationsOccurrences(int count) {
    return '发生 $count 次';
  }

  @override
  String get boNotificationsSettings => '通知设置';

  @override
  String get boNotificationsSettingsIntro => '选择 BookOrbit 为你保留哪些通知。';

  @override
  String get boNotificationsProblemsHint => '选择“仅问题”时，只有失败或需要处理的事项才会通知你。';

  @override
  String get boNotificationLevelOff => '关闭';

  @override
  String get boNotificationLevelProblems => '仅问题';

  @override
  String get boNotificationLevelAll => '全部';

  @override
  String get boNotificationsSaved => '通知设置已保存';

  @override
  String get boNotificationsSaveFailed => '无法保存通知设置';

  @override
  String get boNotificationGroupLibrary => '媒体库';

  @override
  String get boNotificationGroupFiles => '文件';

  @override
  String get boNotificationGroupIntegrations => '集成';

  @override
  String get boNotificationGroupPersonal => '个人';

  @override
  String get boNotifyScanning => '媒体库扫描';

  @override
  String get boNotifyScanningDesc => '媒体库扫描完成、失败或发现缺失书籍时。';

  @override
  String get boNotifyMetadata => '元数据获取';

  @override
  String get boNotifyMetadataDesc => '书籍元数据查询完成或失败时。';

  @override
  String get boNotifyAuthorEnrichment => '作者资料';

  @override
  String get boNotifyAuthorEnrichmentDesc => '作者简介和照片下载完成时。';

  @override
  String get boNotifyFileWriteBack => '写回文件';

  @override
  String get boNotifyFileWriteBackDesc => '将修改的详细信息保存到磁盘上的书籍文件时。';

  @override
  String get boNotifyFileRename => '文件重命名';

  @override
  String get boNotifyFileRenameDesc => '书籍文件按你的命名规则重命名时。';

  @override
  String get boNotifyBulkRename => '批量重命名';

  @override
  String get boNotifyBulkRenameDesc => '批量重命名书籍或在媒体库之间移动书籍完成或失败时。';

  @override
  String get boNotifyMigration => '导入';

  @override
  String get boNotifyMigrationDesc => '从其他书库应用导入完成或失败时。';

  @override
  String get boNotifyBookDock => 'Book Dock';

  @override
  String get boNotifyBookDockDesc => 'Book Dock 添加书籍完成或出现问题时。';

  @override
  String get boNotifyBookRequests => '求书';

  @override
  String get boNotifyBookRequestsDesc => '求书被提交、处理，或所求书籍可获取时。';

  @override
  String get boNotifyEmail => '邮件发送';

  @override
  String get boNotifyEmailDesc => '通过邮件发送书籍成功或失败时。';

  @override
  String get boNotifyAchievements => '成就';

  @override
  String get boNotifyAchievementsDesc => '解锁新成就时。';

  @override
  String get achievementsTitle => '成就';

  @override
  String achievementsEarnedSummary(int earned, int total) {
    return '已获得 $earned/$total';
  }

  @override
  String get achievementsFilterAll => '全部';

  @override
  String get achievementsFilterEarned => '已获得';

  @override
  String get achievementsFilterInProgress => '进行中';

  @override
  String get achievementsFilterLocked => '未解锁';

  @override
  String get achievementsCategoryReading => '阅读';

  @override
  String get achievementsCategoryLibrary => '媒体库';

  @override
  String get achievementsCategoryExploration => '探索';

  @override
  String get achievementsCategoryDedication => '坚持';

  @override
  String get achievementsCategoryDevices => '设备';

  @override
  String get achievementsRarityCommon => '常见';

  @override
  String get achievementsRarityRare => '稀有';

  @override
  String get achievementsRarityEpic => '史诗';

  @override
  String get achievementsRarityLegendary => '传说';

  @override
  String get achievementsLoadFailed => '无法加载成就';

  @override
  String get achievementsNoneMatch => '没有符合此筛选条件的成就';

  @override
  String get achievementsSecretName => '隐藏成就';

  @override
  String get achievementsSecretHint => '继续阅读即可揭晓这个成就。';

  @override
  String achievementsEarnedOn(String date) {
    return '$date 获得';
  }

  @override
  String achievementsWhileReading(String title) {
    return '阅读《$title》时';
  }

  @override
  String achievementsTierOf(int earned, int total) {
    return '第 $earned 级，共 $total 级';
  }

  @override
  String get achievementsTiers => '等级';

  @override
  String get achievementsAllTiers => '已获得全部等级';

  @override
  String achievementsProgress(String current, String threshold) {
    return '$current / $threshold';
  }

  @override
  String achievementsProgressBooks(String current, String threshold) {
    return '$current / $threshold 本书';
  }

  @override
  String achievementsProgressPages(String current, String threshold) {
    return '$current / $threshold 页';
  }

  @override
  String achievementsProgressHours(String current, String threshold) {
    return '$current / $threshold 小时';
  }

  @override
  String achievementsProgressAnnotations(String current, String threshold) {
    return '$current / $threshold 条高亮和笔记';
  }

  @override
  String achievementsProgressRatings(String current, String threshold) {
    return '$current / $threshold 次评分';
  }

  @override
  String achievementsProgressGenres(String current, String threshold) {
    return '$current / $threshold 个分类';
  }

  @override
  String achievementsProgressLanguages(String current, String threshold) {
    return '$current / $threshold 种语言';
  }

  @override
  String achievementsProgressDays(String current, String threshold) {
    return '$current / $threshold 天';
  }

  @override
  String get achievementsHowToGetIt => '如何获得';

  @override
  String achievementsHintReadingPace(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '最近 $days 天你读了 $count 小时。',
      one: '最近 $days 天你读了 1 小时。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintEtaDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '按这个速度还需约 $count 天。',
      one: '按这个速度还需约 1 天。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintEtaWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '按这个速度还需约 $count 周。',
      one: '按这个速度还需约 1 周。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintEtaMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '按这个速度还需约 $count 个月。',
      one: '按这个速度还需约 1 个月。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintDecadeUnread(int count, String decade) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本 $decade 年代的书。',
      one: '书架上还有 1 本 $decade 年代的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintCenturyUnread(int count, String century) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本 $century 年代的书。',
      one: '书架上还有 1 本 $century 年代的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintStalled(String title, String percent, String date) {
    return '《$title》已读 $percent，开始于 $date。';
  }

  @override
  String achievementsHintStalledNoProgress(String title, String date) {
    return '《$title》开始于 $date。';
  }

  @override
  String get achievementsHintUntitledBook => '一本在读的书';

  @override
  String achievementsHintNearlyFinished(int count, String percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 本在读已超过 $percent。',
      one: '有 1 本在读已超过 $percent。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintUnrated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 本已读完的书还没有评分。',
      one: '有 1 本已读完的书还没有评分。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintShortBooks(int count, String pages) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本不足 $pages 页的书。',
      one: '书架上还有 1 本不足 $pages 页的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintAlreadyStarted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已有 $count 本在读。',
      one: '已有 1 本在读。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintLongBooks(int count, String pages) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本不少于 $pages 页的书。',
      one: '书架上还有 1 本不少于 $pages 页的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintOldBooks(int count, String year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本 $year 年之前出版的书。',
      one: '书架上还有 1 本 $year 年之前出版的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintAuthorUnread(String author, int finished, int count) {
    return '$author：已读完 $finished 本，书架上还有 $count 本。';
  }

  @override
  String achievementsHintLanguageUnread(int count, String language) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '书架上还有 $count 本$language的书。',
      one: '书架上还有 1 本$language的书。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintMonthsRead(int count, String year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$year 年至今，你在 $count 个月里读过。',
      one: '$year 年至今，你只在 1 个月里读过。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintMonthsLeft(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还剩 $months。',
      one: '还剩 $months。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintNoLongBook(String pages) {
    return '书架上还没有不少于 $pages 页的书。';
  }

  @override
  String achievementsHintNothingBefore(String year) {
    return '书架上还没有 $year 年之前出版的书。';
  }

  @override
  String achievementsHintTooFewDecades(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '你的书架目前只跨越 $count 个十年。',
      one: '你的书架目前只跨越 1 个十年。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintTooFewCenturies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '你的书架目前只跨越 $count 个世纪。',
      one: '你的书架目前只跨越 1 个世纪。',
    );
    return '$_temp0';
  }

  @override
  String achievementsHintMissedMonth(String month, String year) {
    return '你在$month没有阅读，$year已无法达成。计数将从 1 月重新累计。';
  }

  @override
  String get achievementsSwitch => '成就';

  @override
  String get achievementsSwitchSubtitle =>
      '在 BookOrbit 上记录成就。关闭后，这里和网页端都会隐藏成就。';

  @override
  String get achievementsTurnedOn => '已开启成就';

  @override
  String get achievementsTurnedOff => '已关闭成就';

  @override
  String get achievementsSwitchFailed => '无法在 BookOrbit 上更改成就设置';

  @override
  String get boNotifyReadAlong => '伴读';

  @override
  String get boNotifyReadAlongDesc => '你发起的伴读任务就绪、需要检查或失败时。';

  @override
  String get readAlongCreate => '创建伴读';

  @override
  String get readAlongLoadFailed => '无法确认这本书是否可以创建伴读。';

  @override
  String get readAlongCheckAgain => '重新检查';

  @override
  String get readAlongWhyWorkerOffline => 'BookOrbit 的伴读处理节点当前离线。';

  @override
  String get readAlongWhyWorkerOutdated => 'BookOrbit 的伴读处理节点需要更新才能配合此服务器工作。';

  @override
  String get readAlongWhyFilesMissing => '请先恢复这本书缺失的文件，再创建伴读。';

  @override
  String get readAlongWhyNoEpub => '请为这本书添加一个普通 EPUB，再创建伴读。';

  @override
  String get readAlongWhyNoEpubHasOne => '这本书已有伴读，且没有可用于再生成一个的普通 EPUB。';

  @override
  String get readAlongWhyTooManyTracks => '这本有声书的文件数量超出可创建伴读的范围。';

  @override
  String get readAlongWhyEpubNotAllowed => '该媒体库不接受 EPUB 文件，因此无法添加伴读。';

  @override
  String get readAlongWhyNotMounted => 'BookOrbit 的伴读处理节点无法访问该媒体库的文件夹。';

  @override
  String get readAlongWhyReadOnly => '该媒体库为只读，BookOrbit 无法为其添加跟读功能。';

  @override
  String get readAlongWhyRunning => '这本书的伴读正在创建中。';

  @override
  String get readAlongWhyUnknown => '当前无法为这本书创建伴读。';

  @override
  String get readAlongSheetTitle => '创建伴读';

  @override
  String get readAlongSheetIntro =>
      'BookOrbit 会把朗读音频与电子书正文相互比对，生成一个随音频高亮的 EPUB。';

  @override
  String get readAlongEbook => '电子书';

  @override
  String get readAlongEbookHint => '选择与朗读音频匹配的普通 EPUB。';

  @override
  String get readAlongAudio => '有声书';

  @override
  String readAlongTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条音频',
      one: '1 条音频',
    );
    return '$_temp0';
  }

  @override
  String readAlongExistingTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这本书已有 $count 个伴读',
      one: '这本书已有一个伴读',
    );
    return '$_temp0';
  }

  @override
  String readAlongReplace(String name) {
    return '替换 $name';
  }

  @override
  String readAlongKeepBoth(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '全部保留',
      one: '两者都保留',
    );
    return '$_temp0';
  }

  @override
  String get readAlongKeepHint => '新的伴读会作为另一个文件添加。';

  @override
  String get readAlongReplaceHint => '只有新文件通过检查后才会替换旧文件，阅读位置会保留。';

  @override
  String get readAlongReplaceNotAllowed => '替换伴读需要删除书籍的权限，因此新文件将作为另一个文件添加。';

  @override
  String get readAlongMadeByBookOrbit => '由 BookOrbit 生成';

  @override
  String get readAlongImported => '已导入';

  @override
  String get readAlongLanguage => '朗读语种';

  @override
  String get readAlongPickLanguage => '选择语种';

  @override
  String readAlongLanguageUnsupported(String language) {
    return '语音模型不认识这本书的语种（$language）。';
  }

  @override
  String get readAlongLanguageFromBook => '来自这本书的详细信息。';

  @override
  String get readAlongLanguageIsDefault => '你的默认语种。';

  @override
  String get readAlongLanguageSaved => '已保存为你的默认语种。';

  @override
  String get readAlongSetDefault => '设为默认';

  @override
  String get readAlongDefaultFailed => '无法保存你的默认语种。';

  @override
  String get readAlongHighlighting => '高亮方式';

  @override
  String get readAlongSentence => '句子';

  @override
  String get readAlongSentenceHint => '每次高亮一句。推荐。';

  @override
  String get readAlongWord => '单词';

  @override
  String get readAlongWordHint => '逐词高亮。耗时更长、文件更大，仍是实验性功能。';

  @override
  String readAlongEstimatedSize(String size) {
    return '预计大小：$size';
  }

  @override
  String get readAlongBackgroundNote =>
      '任务在服务器上运行，你可以关闭此页。长篇有声书可能需要数小时；某语种首次运行还会下载其语音模型。';

  @override
  String readAlongLowDisk(String needed, String free) {
    return '磁盘空间不足：这大约需要 $needed 的工作空间，而处理节点只剩 $free。';
  }

  @override
  String get readAlongStart => '开始';

  @override
  String get readAlongStartFailed => '无法开始伴读，请重试。';

  @override
  String get readAlongStartInvalid => '所选的某些文件已不在这本书上，请检查后重试。';

  @override
  String get readAlongStartOffline => 'BookOrbit 的伴读处理节点离线，请稍后再试。';

  @override
  String get readAlongNotAllowed => '你没有执行该操作的权限。';

  @override
  String get readAlongGone => '这个伴读任务已不存在。';

  @override
  String get readAlongMovedOn => '该任务已经推进，现在显示的是它的实际状态。';

  @override
  String get readAlongActionFailed => '操作未成功，请重试。';

  @override
  String readAlongStartedBy(String name) {
    return '由 $name 发起';
  }

  @override
  String get readAlongStartedByOther => '由其他用户发起';

  @override
  String get readAlongWaiting => '等待开始';

  @override
  String get readAlongNextInLine => '排队下一个';

  @override
  String readAlongJobsAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '前面还有 $count 个任务',
      one: '前面还有 1 个任务',
    );
    return '$_temp0';
  }

  @override
  String get readAlongStopping => '正在停止';

  @override
  String get readAlongStoppingHint => '完成当前步骤后即停止，不会向这本书添加任何内容。';

  @override
  String get readAlongStagePreparingAudio => '准备音频';

  @override
  String get readAlongStageDownloadingModel => '下载语音模型';

  @override
  String get readAlongStageListening => '聆听朗读音频';

  @override
  String get readAlongStageMarkingUp => '标注电子书正文';

  @override
  String get readAlongStageAligning => '将正文与朗读匹配';

  @override
  String get readAlongStageChecking => '检查结果';

  @override
  String get readAlongStagePublishing => '将伴读添加到这本书';

  @override
  String get readAlongStageWorking => '处理中';

  @override
  String readAlongFileOf(int current, int total) {
    return '文件 $current/$total';
  }

  @override
  String readAlongTrackOf(int current, int total) {
    return '音轨 $current/$total';
  }

  @override
  String readAlongChapterOf(int current, int total) {
    return '章节 $current/$total';
  }

  @override
  String readAlongStepOf(int current, int total) {
    return '步骤 $current/$total';
  }

  @override
  String get readAlongFirstRun => '该语种首次运行';

  @override
  String get readAlongJustStarted => '刚刚开始';

  @override
  String readAlongRunningFor(String duration) {
    return '已运行 $duration';
  }

  @override
  String get readAlongStepAudio => '音频';

  @override
  String get readAlongStepSpeech => '语音';

  @override
  String get readAlongStepText => '正文';

  @override
  String get readAlongStepAlign => '匹配';

  @override
  String get readAlongStepCheck => '检查';

  @override
  String get readAlongStepAdd => '添加';

  @override
  String get readAlongReviewTitle => '待确认';

  @override
  String readAlongReviewMatched(String percent) {
    return '$percent 的正文与朗读匹配成功，添加到书里之前请先检查。';
  }

  @override
  String get readAlongReviewPlain => '添加到书里之前请先检查。';

  @override
  String get readAlongReviewWeb => '若要排除某些章节重新匹配，请在网页版 BookOrbit 中打开这本书。';

  @override
  String readAlongReviewExpires(String date) {
    return '若不在 $date 前确认，它会被自动丢弃。';
  }

  @override
  String get readAlongAddAnyway => '仍然添加';

  @override
  String get readAlongDiscard => '丢弃';

  @override
  String get readAlongDiscardPrompt => '丢弃这个伴读？';

  @override
  String get readAlongKeepIt => '保留';

  @override
  String get readAlongReady => '伴读已就绪';

  @override
  String get readAlongReadyWarnings => '伴读已就绪（有警告）';

  @override
  String get readAlongAdded => '已作为新的 EPUB 添加到这本书。';

  @override
  String get readAlongReplaced => '已替换旧的伴读，阅读位置保留。';

  @override
  String readAlongMatchedSentences(String matched, String total) {
    return '$total 句中有 $matched 句与朗读匹配';
  }

  @override
  String readAlongAudioUsed(String percent) {
    return '已使用 $percent 的音频';
  }

  @override
  String readAlongOutside(String chapters) {
    return '不在朗读范围内，因此保持无音频：$chapters。';
  }

  @override
  String readAlongOutsideMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还有 $count 章',
      one: '还有 1 章',
    );
    return '$_temp0';
  }

  @override
  String get readAlongWarnUnaligned => '有音轨无法完成匹配。';

  @override
  String get readAlongWarnUnmatched => '电子书正文中有相当一部分未能与朗读匹配。';

  @override
  String get readAlongWarnInterpolated => '部分正文的时间是在可信匹配之间估算得出。';

  @override
  String get readAlongWarnDropped => '部分电子书正文未纳入高亮。';

  @override
  String get readAlongFailed => '伴读创建失败';

  @override
  String get readAlongCancelled => '伴读已取消';

  @override
  String get readAlongDiscarded => '伴读已丢弃';

  @override
  String get readAlongNothingAdded => '未向这本书添加任何内容。';

  @override
  String get readAlongExpired => '14 天内未确认，因此未向这本书添加任何内容。';

  @override
  String readAlongRetryUntil(String date) {
    return '重试会从最后一个完成的步骤继续，直到 $date。';
  }

  @override
  String get readAlongStartOver => '重新开始';

  @override
  String get readAlongCancel => '取消伴读';

  @override
  String get readAlongCancelPrompt => '取消这个伴读？';

  @override
  String get readAlongKeepRunning => '继续运行';

  @override
  String get readAlongErrorWorkerOffline => 'BookOrbit 无法连接它的伴读处理节点。';

  @override
  String get readAlongErrorWorkerCrashed => '伴读处理节点意外停止。';

  @override
  String get readAlongErrorSourceMissing => '某个所选文件已不存在。';

  @override
  String get readAlongErrorSourceChanged => '某个所选文件在任务开始后发生了变化。';

  @override
  String get readAlongErrorInvalidSource => '无法读取该 EPUB 或有声书。';

  @override
  String get readAlongErrorLanguage => '语音模型不认识所选语种。';

  @override
  String get readAlongErrorStorage => '处理节点上的可用磁盘空间不足以完成任务。';

  @override
  String get readAlongErrorAudio => '无法准备该有声书。';

  @override
  String get readAlongErrorModel => '无法下载语音模型。';

  @override
  String get readAlongErrorListening => '聆听朗读音频时语音识别失败。';

  @override
  String get readAlongErrorMarkup => '无法为匹配准备电子书正文。';

  @override
  String get readAlongErrorAlignment => '正文无法与朗读匹配。';

  @override
  String get readAlongErrorOutput => '新生成的 EPUB 未通过检查。';

  @override
  String get readAlongErrorPublish => '新 EPUB 无法添加到这本书。';

  @override
  String get readAlongErrorDiscarded => '它在确认环节被丢弃。';

  @override
  String get readAlongErrorCancelled => '它已被取消。';

  @override
  String get readAlongErrorUnknown => '创建伴读时出现问题。';

  @override
  String get fileInfoNoAudiobook => '尚无有声书';

  @override
  String get fileInfoNoEbook => '尚无电子书';

  @override
  String get fileInfoRequestedBySomeone => '已由他人请求';

  @override
  String get fileInfoOwnedSeparately => '在你的媒体库中是一本独立的书';

  @override
  String get fileInfoCopyPath => '复制路径';

  @override
  String get fileInfoSave => '保存副本';

  @override
  String get fileInfoSaveFailed => '无法保存文件';

  @override
  String get fileInfoDeleteTitle => '删除文件？';

  @override
  String fileInfoDeletePrompt(String name) {
    return '「$name」将从服务器删除，此操作无法撤销。';
  }

  @override
  String get fileInfoDeleteLast => '这是这本书最后一个音频或电子书文件，删除后该书会显示为缺失。';

  @override
  String get fileInfoDeleteNotAllowed => '你没有删除文件的权限';

  @override
  String get chapterSourceEmbedded => '读取自音频文件';

  @override
  String get chapterSourceTracks => '每个音频文件一章，未保存';

  @override
  String get chapterSourceProvider => '来自获取的元数据';

  @override
  String get chapterSourceMigration => '从 Audiobookshelf 导入';

  @override
  String get chapterSourceManual => '在 BookOrbit 中编辑';

  @override
  String chapterSourceManualBy(String name) {
    return '由 $name 编辑';
  }

  @override
  String get chapterSourceNone => '尚无章节';

  @override
  String get chapterProtected => '已保护，重新扫描不会覆盖';

  @override
  String get chapterNotProtected => '重新扫描可能替换这些章节';

  @override
  String get chapterProtectOnSave => '保护，不受重新扫描影响';

  @override
  String get chapterGetFrom => '章节来源';

  @override
  String get chapterFromFiles => '音频文件';

  @override
  String get chapterFromEbookToc => '电子书目录';

  @override
  String get chapterFromReadAlong => '伴读';

  @override
  String get chapterFromHistory => '历史版本';

  @override
  String get chapterHistoryTitle => '历史版本';

  @override
  String get chapterHistoryEmpty => '保存过的版本会显示在这里。';

  @override
  String chapterHistoryBy(String source, String name) {
    return '$source（$name）';
  }

  @override
  String get chapterReadingFiles => '正在读取音频文件…';

  @override
  String get chapterRevertToFiles => '还原为文件章节';

  @override
  String get chapterRevertTitle => '回到文件中的章节？';

  @override
  String get chapterRevertMessage =>
      'BookOrbit 会重新读取音频文件中的章节，并取消对重新扫描的保护。未保存的修改会丢失，当前列表会存入历史版本。';

  @override
  String get chapterReverted => '章节已还原为音频文件中的章节';

  @override
  String get chapterWriteFiles => '写入文件';

  @override
  String get chapterWriteTitle => '将章节写入音频文件？';

  @override
  String chapterWriteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这将用这些章节重写本书的 $count 个音频文件。',
      one: '这将用这些章节重写本书的音频文件。',
    );
    return '$_temp0 音频本身原样复制。已下载本书的设备在重新下载前仍保留原副本。';
  }

  @override
  String get chapterWriteConfirm => '写入';

  @override
  String get chapterWriting => '正在将章节写入音频文件…';

  @override
  String chapterWritten(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '章节已写入全部 $count 个音频文件',
      one: '章节已写入音频文件',
    );
    return '$_temp0';
  }

  @override
  String chapterWrittenPartly(int written, int total) {
    return '章节已写入 $total 个文件中的 $written 个，其余保持原样。';
  }

  @override
  String get chapterStaleTitle => '这些章节已被改动';

  @override
  String get chapterStaleMessage =>
      '在你打开之后，其他人保存了这些章节。请重新加载查看对方的版本；在重新加载前你的修改仍会保留。';

  @override
  String get chapterReload => '重新加载';

  @override
  String get chapterKeepEditing => '继续编辑';

  @override
  String get matchExplicitYes => '标记为敏感内容';

  @override
  String get matchExplicitNo => '无敏感内容标记';

  @override
  String get matchAbridgedYes => '删节版';

  @override
  String get matchAbridgedNo => '未删节';

  @override
  String boQuickMatchBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这 $count 本书',
      one: '这本书',
    );
    return 'BookOrbit 会查找 $_temp0，并按其元数据设置填入查找到的内容。';
  }

  @override
  String get boQuickMatchIgnoreCache => '重新询问每个来源';

  @override
  String get boQuickMatchIgnoreCacheHint => '跳过已保存的结果。更慢，且更消耗各来源的请求配额。';

  @override
  String boAdminServerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个邮件服务器',
      one: '1 个邮件服务器',
      zero: '尚无',
    );
    return '$_temp0';
  }

  @override
  String get boEmailTitle => '通过邮件发送';

  @override
  String get boEmailSubtitle => '发送书籍用的设备、邮件服务器与模板';

  @override
  String get boEmailTabDevices => '设备';

  @override
  String get boEmailTabServers => '邮件服务器';

  @override
  String get boEmailTabTemplates => '模板';

  @override
  String get boEmailTabHistory => '发送记录';

  @override
  String get boEmailName => '名称';

  @override
  String boEmailDeleteTitle(String name) {
    return '删除「$name」？';
  }

  @override
  String get boEmailMakeDefault => '设为默认';

  @override
  String get boEmailBadgeDefault => '默认';

  @override
  String get boEmailBadgeShared => '已共享';

  @override
  String get boEmailBadgeSystem => '密码重置';

  @override
  String get boEmailBadgeBuiltIn => '内置';

  @override
  String get boEmailDevicesEmpty => '尚无设备。添加电子阅读器的邮箱地址即可向它发送书籍。';

  @override
  String get boEmailAddDevice => '添加设备';

  @override
  String get boEmailNewDevice => '新建设备';

  @override
  String get boEmailDeviceNameHint => '我的 Kindle';

  @override
  String get boEmailDeviceAddress => '邮箱地址';

  @override
  String get boEmailDeviceType => '设备类型';

  @override
  String get boEmailDeviceNone => '个人或收件箱';

  @override
  String get boEmailDeviceKindle => 'Kindle';

  @override
  String get boEmailDeviceKobo => 'Kobo';

  @override
  String get boEmailDeviceOther => '其他电子阅读器';

  @override
  String get boEmailKindleHint => 'Kindle 会以“convert”为主题接收，且邮件只支持 EPUB 和 PDF。';

  @override
  String boEmailKindleApprove(String address) {
    return 'Kindle 会丢弃来自陌生地址的邮件。请在亚马逊的 Personal Document Settings 中把 $address 加入白名单。';
  }

  @override
  String get boEmailKindleApproveNoServer => '请先添加邮件服务器，才能看到 Kindle 需要白名单的地址。';

  @override
  String get boEmailFormat => '格式';

  @override
  String get boEmailFormatPrimary => '书籍主文件';

  @override
  String get boEmailFormatHint => '若书籍没有该格式，则发送主文件。';

  @override
  String get boEmailReadAlong => '伴读书籍';

  @override
  String get boEmailReadAlongAuto => '自动';

  @override
  String get boEmailReadAlongAutoHint => '能生成纯文本版就发纯文本版，否则发送原文件。';

  @override
  String get boEmailReadAlongText => '仅文本';

  @override
  String get boEmailReadAlongTextHint => '去掉朗读音频，体积适合邮件发送。';

  @override
  String get boEmailReadAlongOriginal => '含朗读音频';

  @override
  String get boEmailReadAlongOriginalHint =>
      '保留朗读音频，通常 100 MB 以上，超过多数邮件服务器的限制。';

  @override
  String get boEmailTemplate => '模板';

  @override
  String get boEmailTemplateYourDefault => '你的默认模板';

  @override
  String get boEmailTemplateKindleHint => 'Kindle 不显示邮件正文，因此会跳过模板。';

  @override
  String get boEmailDefaultDevice => '默认设备';

  @override
  String get boEmailDefaultDeviceHint => '发送书籍时优先选中。';

  @override
  String get boEmailSendTest => '发送测试邮件';

  @override
  String get boEmailTestSubject => '来自 Absorb 的测试邮件';

  @override
  String boEmailTestBody(String name) {
    return '这是 Absorb 发出的测试邮件。你能看到这封信，说明发送给 $name 的书籍也会到达这里。';
  }

  @override
  String boEmailTestSent(String name) {
    return '测试邮件已发送给 $name';
  }

  @override
  String boEmailTestFailed(String error) {
    return '测试邮件未发出：$error';
  }

  @override
  String get boEmailDeleteDevice => '删除设备';

  @override
  String get boEmailDeleteDeviceBody => '它的发送记录会保留。';

  @override
  String get boEmailDeviceRequired => '请填写名称和邮箱地址';

  @override
  String get boEmailLastSendFailed => '上次发送失败';

  @override
  String get boEmailGroups => '分组';

  @override
  String get boEmailGroupsHint => '一次发送给多个设备。';

  @override
  String get boEmailNewGroup => '新建分组';

  @override
  String get boEmailGroupNameHint => '读书会';

  @override
  String get boEmailGroupMembers => '组内设备';

  @override
  String get boEmailGroupMembersEmpty => '请先添加设备。';

  @override
  String boEmailGroupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台设备',
      one: '1 台设备',
      zero: '没有设备',
    );
    return '$_temp0';
  }

  @override
  String get boEmailDeleteGroup => '删除分组';

  @override
  String get boEmailDeleteGroupBody => '组内设备会保留。';

  @override
  String get boEmailGroupRequired => '请填写分组名称';

  @override
  String get boEmailServersEmptyManage => '尚无邮件服务器。添加一个后即可发送书籍。';

  @override
  String get boEmailServersEmpty => '尚无邮件服务器。请让管理员添加一个。';

  @override
  String get boEmailAddServer => '添加邮件服务器';

  @override
  String get boEmailNewServer => '新建邮件服务器';

  @override
  String get boEmailServerPresetOther => '其他';

  @override
  String get boEmailServerPresetHint => '选择预设会自动填入主机、端口和加密方式，你仍可修改。';

  @override
  String get boEmailServerHost => '主机';

  @override
  String get boEmailServerPort => '端口';

  @override
  String get boEmailServerSecurity => '加密方式';

  @override
  String get boEmailServerSecurityNone => '无';

  @override
  String get boEmailServerSecurityHint => '587 端口用 STARTTLS，465 端口用 SSL/TLS。';

  @override
  String get boEmailServerNeedsPassword => '使用密码登录';

  @override
  String get boEmailServerUsername => '用户名';

  @override
  String get boEmailServerPassword => '密码';

  @override
  String get boEmailServerAppPassword => '应用专用密码';

  @override
  String get boEmailServerPasswordKeep => '已保存。输入新值可替换';

  @override
  String get boEmailServerAppPasswordHint => 'Gmail 和 iCloud 需要应用专用密码，而不是账号密码。';

  @override
  String get boEmailServerFromName => '发件人名称';

  @override
  String get boEmailServerFromAddress => '发件人地址';

  @override
  String get boEmailServerFromAddressHint => 'Kindle 用户需要把这个地址加入白名单。';

  @override
  String get boEmailServerShare => '共享给所有人';

  @override
  String get boEmailServerShareHint => '其他人可以通过该服务器发送书籍，但看不到密码。';

  @override
  String get boEmailServerSystem => '发送密码重置与登录链接';

  @override
  String get boEmailServerSystemHint => 'BookOrbit 自身邮件所使用的服务器。';

  @override
  String get boEmailServerVerifyTls => '校验服务器证书';

  @override
  String get boEmailServerVerifyTlsHint => '仅在你自己网络内、使用自签名证书的服务器上才建议关闭。';

  @override
  String get boEmailServerTest => '测试连接';

  @override
  String get boEmailServerTestSaveFirst => '请先保存再测试';

  @override
  String get boEmailServerTestOk => '已连接';

  @override
  String boEmailServerTestFailed(String error) {
    return '无法连接：$error';
  }

  @override
  String get boEmailServerDelete => '删除邮件服务器';

  @override
  String get boEmailServerDeleteBody => '所有与它共享的人都会失去该服务器。';

  @override
  String get boEmailServerSystemFirst => '请先在该服务器上关闭密码重置，再删除它。';

  @override
  String get boEmailServerRequired => '请填写名称和主机';

  @override
  String get boEmailServerNotYours => '该服务器由他人添加，只有本人可以修改。';

  @override
  String get boEmailTemplatesEmpty => '尚无模板。';

  @override
  String get boEmailNewTemplate => '新建模板';

  @override
  String get boEmailTemplateSubject => '主题';

  @override
  String get boEmailTemplateMessage => '正文';

  @override
  String get boEmailTemplateInsert => '插入';

  @override
  String get boEmailTemplateInsertHint => '插入到光标所在位置。书籍没有的字段不会输出任何内容。';

  @override
  String get boEmailVarBook => '书籍';

  @override
  String get boEmailVarFile => '文件';

  @override
  String get boEmailVarOther => '其他';

  @override
  String get boEmailTemplatePreview => '预览';

  @override
  String get boEmailTemplatePreviewNone => '先发送一次书籍，才能对照书籍预览模板。';

  @override
  String boEmailTemplateAttached(String name) {
    return '附件：$name';
  }

  @override
  String get boEmailTemplateBuiltIn => '内置模板，仅管理员可修改。';

  @override
  String get boEmailTemplateKindleNote => 'Kindle 从不使用模板，主题一律为“convert”。';

  @override
  String get boEmailTemplateDelete => '删除模板';

  @override
  String get boEmailTemplateDeleteBody => '使用它的设备会回到你的默认模板。';

  @override
  String get boEmailTemplateRequired => '请填写名称和主题';

  @override
  String get boEmailHistoryEmpty => '尚无发送记录。';

  @override
  String get boEmailHistoryAll => '全部';

  @override
  String get boEmailHistoryEveryone => '所有人';

  @override
  String get boEmailStatusSent => '已发送';

  @override
  String get boEmailStatusSending => '发送中';

  @override
  String boEmailStatusRetrying(int attempt) {
    return '重试中（第 $attempt 次）';
  }

  @override
  String get boEmailStatusFailed => '失败';

  @override
  String boEmailTo(String name) {
    return '发给 $name';
  }

  @override
  String get boEmailResend => '重新发送';

  @override
  String get boEmailResent => '正在重新发送';

  @override
  String get boEmailForget => '从记录中移除';

  @override
  String get boEmailLoadMore => '加载更多';

  @override
  String get boEmailUnknownBook => '已删除的书籍';

  @override
  String get boEmailSendNoServer => '此服务器尚未配置邮件服务器。';

  @override
  String get boEmailSendAskAdmin => '请让管理员添加一个。';

  @override
  String get boEmailSendNoDevices => '请先添加接收这本书的设备。';

  @override
  String get boEmailSendOptions => '选项';

  @override
  String get boEmailSendFormatEach => '各设备自己的格式';

  @override
  String get boEmailSendServer => '邮件服务器';

  @override
  String get boEmailSendButton => '发送';

  @override
  String boEmailSendGets(String format, String size) {
    return '将收到 $format · $size';
  }

  @override
  String boEmailSendMissing(String format, String got) {
    return '没有 $format，将发送 $got';
  }

  @override
  String boEmailSendKindleRejects(String format) {
    return 'Kindle 不接受通过邮件发送 $format';
  }

  @override
  String boEmailSendOverKindle(String size) {
    return '$size，超过 Kindle 的 50 MB 限制';
  }

  @override
  String boEmailSendOverGmail(String size) {
    return '$size，超过 Gmail 的 25 MB 限制';
  }

  @override
  String boEmailSendNarrated(String size) {
    return '将收到含朗读音频的版本 · $size';
  }

  @override
  String boEmailSendHanding(String server) {
    return '正通过 $server 发送';
  }

  @override
  String boEmailSendAccepted(String server) {
    return '已通过 $server 发出';
  }

  @override
  String boEmailSendFailedLine(String error) {
    return '未发送：$error';
  }

  @override
  String get boEmailSendStillGoing => '仍在发送，完成后你会收到通知。';

  @override
  String get boEmailKindleOriginal => 'Kindle 无法接收含朗读音频的版本，请改为仅文本。';

  @override
  String get boEmailNoCopy => '无法生成去掉朗读音频的副本。';

  @override
  String get boForgotLink => '忘记密码？';

  @override
  String get boForgotTitle => '重置你的密码';

  @override
  String get boForgotBody => '输入账号邮箱，服务器会发送一条用于设置新密码的链接。';

  @override
  String get boForgotSend => '发送链接';

  @override
  String get boForgotSent => '如果该邮箱属于某个账号，链接已在路上。打开链接设置新密码后在此登录。';

  @override
  String get boForgotNotSetUp => '此服务器未配置邮件发送，请向管理者索取密码链接。';

  @override
  String get boForgotTooMany => '尝试次数过多，请稍后再试。';

  @override
  String get boActivityTitle => '阅读活动';

  @override
  String get boActivityPrivate => '将其阅读活动设为私密';

  @override
  String get boActivitySharesSummary => '共享摘要。对方可以看到你查看过。';

  @override
  String get boActivitySharesDetails => '共享详细信息，包括书籍。对方可以看到你查看过。';

  @override
  String get boActivityNotice => '对方可以看到你查看过此项。';

  @override
  String get boActivityNowPrivate => '对方已不再共享阅读活动。';

  @override
  String get boActivityLoadFailed => '无法加载阅读活动。';

  @override
  String get boActivityEmpty => '此时间段没有阅读记录';

  @override
  String get boActivityReadingTime => '阅读时长';

  @override
  String get boActivitySessions => '会话';

  @override
  String get boActivityActiveDays => '活跃天数';

  @override
  String get boActivityStarted => '开始阅读的书';

  @override
  String get boActivityFinished => '读完的书';

  @override
  String get boActivityTrend => '每日阅读';

  @override
  String get boActivitySources => '阅读设备';

  @override
  String get boActivityFormats => '格式';

  @override
  String get boActivityGenres => '分类';

  @override
  String get boActivityTopBooks => '阅读最多';

  @override
  String get boActivityRecentBooks => '最近阅读';

  @override
  String get boActivityTopAuthors => '热门作者';

  @override
  String get boActivityTopGenres => '热门分类';

  @override
  String get boActivityTopSeries => '热门系列';

  @override
  String get boActivityTopNarrators => '热门朗读者';

  @override
  String get boActivityUntitled => '无标题书籍';

  @override
  String get boActivitySourceWeb => '网页阅读器';

  @override
  String get boActivitySourceIos => 'iOS 应用';

  @override
  String get boActivitySourceWatch => 'Apple Watch';

  @override
  String get boActivitySourceAndroid => 'Android 应用';

  @override
  String get boActivitySourceManual => '手动';

  @override
  String get boActivitySourceUnknown => '未知';

  @override
  String get boActivityGenreSciFi => '科幻';

  @override
  String get boActivityGenreFantasy => '奇幻';

  @override
  String get boActivityGenreMystery => '悬疑与惊悚';

  @override
  String get boActivityGenreRomance => '言情';

  @override
  String get boActivityGenreHorror => '恐怖';

  @override
  String get boActivityGenreHistory => '历史与传记';

  @override
  String get boActivityGenreScience => '科学与技术';

  @override
  String get boActivityGenreBusiness => '商业与经济';

  @override
  String get boActivityGenreSelf => '自我成长';

  @override
  String get boActivityGenreSociety => '社会与文化';

  @override
  String get boActivityGenreChildren => '儿童与青少年';

  @override
  String get boActivityGenreComics => '漫画与图像小说';

  @override
  String get boActivityGenrePoetry => '诗歌';

  @override
  String get boActivityGenreOther => '其他';

  @override
  String boActivityDays(int count) {
    return '$count 天';
  }

  @override
  String boActivityMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String boActivityHours(double count) {
    return '$count 小时';
  }

  @override
  String get loginBoKeyOrLink => 'API 密钥或魔法链接';

  @override
  String get loginBoKeyOrLinkDescription =>
      '使用 BookOrbit 的 API 密钥、魔法链接登录，或粘贴密码链接来设置密码。';

  @override
  String get boPermLibraryMergeBooks => '合并与关联书籍';

  @override
  String get boPermLibraryGenerateReadAloud => '生成伴读有声书';

  @override
  String get boPermApiKeys => '创建 API 密钥';

  @override
  String get boAdminApiKeysSubtitle => '允许本服务器使用密钥，并限制其最长有效期';

  @override
  String get boAccountApiKeysSubtitle => '无需密码即可登录的密钥';

  @override
  String get boAccountKeySession => '已使用 API 密钥登录';

  @override
  String get boAccountKeySessionSubtitle => '密码、会话和密钥需通过密码登录管理';

  @override
  String get boAccountKeyReadOnly => '此密钥为只读，您的操作不会保存到服务器。';

  @override
  String get boUserApiKeysSubtitle => '签发给此人登录 Absorb 用的密钥，或撤销其密钥';

  @override
  String get boApiKeysTitle => 'API 密钥';

  @override
  String boApiKeysForUser(String name) {
    return '$name 的 API 密钥';
  }

  @override
  String get boApiKeysIntro =>
      '密钥可用于脚本或另一个 Absorb，无需密码即可登录。它的权限不会超过您本人，还可以进一步收窄。';

  @override
  String boApiKeysIntroAdmin(String name) {
    return '密钥可让 $name 无需密码即可登录，权限不会超过其本人，并以其身份运行。';
  }

  @override
  String get boApiKeysDisabled => '此服务器已关闭 API 密钥功能';

  @override
  String get boApiKeysNoPermission => '您的账号无权创建 API 密钥。可由管理员授予权限，或由其代您签发。';

  @override
  String boApiKeysLimit(int count) {
    return '每人最多可有 $count 个有效密钥。请先撤销一个。';
  }

  @override
  String get boApiKeysEmpty => '还没有 API 密钥';

  @override
  String get boApiKeyCreate => '新建密钥';

  @override
  String get boApiKeyIssue => '签发密钥';

  @override
  String boApiKeyIssueFor(String name) {
    return '为 $name 签发密钥';
  }

  @override
  String get boApiKeyCreateHint => '密钥仅在创建后显示一次。';

  @override
  String get boApiKeyName => '名称';

  @override
  String get boApiKeyNameHint => '这个密钥用来做什么？';

  @override
  String get boApiKeyAccess => '访问权限';

  @override
  String get boApiKeyAccessRead => '只读';

  @override
  String get boApiKeyAccessWrite => '读写';

  @override
  String get boApiKeyAccessReadHint => '只能查询，不能修改。使用只读密钥时 Absorb 无法保存进度。';

  @override
  String get boApiKeyAccessWriteHint => 'Absorb 保存进度、书签和设置所需的权限。';

  @override
  String get boApiKeyExpires => '到期时间';

  @override
  String get boApiKeyExpiryNever => '永不';

  @override
  String boApiKeyExpiryDays(int count) {
    return '$count 天';
  }

  @override
  String boApiKeyExpiryCapped(int count) {
    return '本服务器的密钥有效期上限为 $count 天。';
  }

  @override
  String get boApiKeyAdmin => '管理员权限';

  @override
  String get boApiKeyAdminHint => '该密钥可完成管理员的全部操作，且不能限制到指定媒体库。';

  @override
  String get boApiKeyPermissions => '权限';

  @override
  String get boApiKeyPermissionsHint => '选择密钥可用的权限。全部不选时，仍可读取媒体库和个人数据。';

  @override
  String get boApiKeyAdminHasAll => '管理员密钥拥有全部权限。';

  @override
  String get boApiKeyNoGrantable => '该账号没有可授予密钥的权限。';

  @override
  String get boApiKeyLibraries => '媒体库';

  @override
  String get boApiKeyAllLibraries => '所有媒体库';

  @override
  String get boApiKeyRename => '重命名';

  @override
  String get boApiKeyRegenerate => '重新生成';

  @override
  String get boApiKeyRegenerateTitle => '重新生成此密钥？';

  @override
  String boApiKeyRegenerateBody(String name) {
    return '「$name」将获得新密钥，旧密钥立即失效。所有使用旧密钥的地方都需要更新。';
  }

  @override
  String get boApiKeyRevoke => '撤销';

  @override
  String get boApiKeyRevokeTitle => '撤销此密钥？';

  @override
  String boApiKeyRevokeBody(String name) {
    return '「$name」将立即失效，所有使用它的会话都会被登出。';
  }

  @override
  String get boApiKeyRevoked => '密钥已撤销';

  @override
  String get boApiKeyRevokeAll => '全部撤销';

  @override
  String get boApiKeyRevokeAllTitle => '撤销所有密钥？';

  @override
  String boApiKeyRevokeAllBody(int count) {
    return '$count 个密钥将立即失效，所有使用它们的会话都会被登出。';
  }

  @override
  String boApiKeyRevokedCount(int count) {
    return '已撤销 $count 个密钥';
  }

  @override
  String boApiKeyRevokedOn(String date) {
    return '撤销于 $date';
  }

  @override
  String boApiKeyExpiredOn(String date) {
    return '已于 $date 过期';
  }

  @override
  String boApiKeyExpiresSoon(String date) {
    return '即将于 $date 到期';
  }

  @override
  String boApiKeyExpiresOn(String date) {
    return '将于 $date 到期';
  }

  @override
  String get boApiKeyNeverExpires => '永不过期';

  @override
  String get boApiKeyNeverUsed => '从未使用';

  @override
  String boApiKeyLastUsed(String date) {
    return '最后使用于 $date';
  }

  @override
  String boApiKeyLastUsedFrom(String date, String ip) {
    return '最后于 $date 从 $ip 使用';
  }

  @override
  String boApiKeyLibrariesOnly(String names) {
    return '仅 $names';
  }

  @override
  String boApiKeyIssuedBy(String name) {
    return '由 $name 签发';
  }

  @override
  String get boApiKeyAdminBadge => '管理员';

  @override
  String get boApiKeyExpiringBadge => '即将到期';

  @override
  String get boApiKeyExpiredBadge => '已过期';

  @override
  String get boApiKeyRevokedBadge => '已撤销';

  @override
  String get boApiKeyRevealHint => '请立即复制或发送到其他设备，之后将不再显示。';

  @override
  String get boApiKeyCopy => '复制密钥';

  @override
  String get boApiKeyCopied => '密钥已复制';

  @override
  String get boApiKeySignInElsewhere => '在其他设备登录';

  @override
  String get boApiKeyRevealWarning => '密钥仅显示这一次。如遗失，请重新生成。';

  @override
  String boApiKeyShareDescription(String username) {
    return '在另一台设备上打开此链接或扫描二维码，即可使用此密钥以 $username 的身份登录 Absorb。';
  }

  @override
  String boApiKeyShareWarning(String name) {
    return '任何持有此链接的人都可以使用密钥「$name」，直到它被撤销。';
  }

  @override
  String get boApiKeyErrorExpiryCap => '该有效期超出服务器允许的上限';

  @override
  String get boApiKeyErrorOwner => '此账号目前无法持有密钥：账号已被停用或没有创建权限';

  @override
  String get boApiKeyErrorAdminLibraries => '管理员密钥不能限制到指定媒体库';

  @override
  String get boApiKeyErrorScope => '该密钥申请的权限超出了其所属用户的权限';

  @override
  String get boApiKeyErrorKeySession => '通过密钥登录的会话无法管理密钥';

  @override
  String get boApiKeySettingsSaved => 'API 密钥设置已保存';

  @override
  String get boApiKeySettingsIntro => '这些设置适用于服务器上的所有密钥。';

  @override
  String get boApiKeySettingsEnabled => '允许 API 密钥';

  @override
  String get boApiKeySettingsEnabledHint => '关闭后会拒绝所有密钥但不撤销任何一个，同时禁止新建';

  @override
  String get boApiKeySettingsMaxLifetime => '最长有效期';

  @override
  String get boApiKeySettingsMaxLifetimeHint =>
      '新建和重新生成的密钥不能超过此期限，已有密钥的到期时间保持不变。';

  @override
  String get boApiKeySettingsNoLimit => '无限制';

  @override
  String get boApiKeySettingsCustom => '自定义';

  @override
  String get boApiKeySettingsCustomDays => '天';

  @override
  String boApiKeySettingsCustomRange(int max) {
    return '介于 1 到 $max 天之间';
  }

  @override
  String get boUserKeyLink => '带 API 密钥的登录链接';

  @override
  String get boUserKeyLinkSubtitle => '创建一个拥有此人全部权限的密钥，并显示可让其登录 Absorb 的二维码';

  @override
  String get boApiKeyLinkName => 'Absorb 登录';

  @override
  String boApiKeyLinkFor(String name) {
    return '$name 的登录链接';
  }

  @override
  String get liquidGlassNavLabel => '液态玻璃';

  @override
  String get liquidGlassNavSubtitle => '为标签栏、媒体库胶囊和提示条启用 iOS 玻璃效果';

  @override
  String get materialExpressiveLabel => 'Expressive 风格';

  @override
  String get materialExpressiveSubtitle => '更圆润的卡片与更活泼的控件造型';

  @override
  String get materialExpressiveInfoTitle => 'Expressive 风格';

  @override
  String get materialExpressiveInfoContent =>
      '卡片圆角更大（24 → 34），章节、倍率、定时器、书签按钮改用新形状与按压回弹；设置里的开关、加载动画和卡片章节进度条同步换新。播放键保持原样式。';

  @override
  String get readerLocating => '正在定位上次阅读的位置…';

  @override
  String get readerCurrentChapter => '当前';

  @override
  String get appIconLabel => '应用图标';

  @override
  String get appIconClassic => '经典';

  @override
  String get appIconAurora => '极光';

  @override
  String get appIconLight => '浅色';

  @override
  String get appIconTeal => '青色';

  @override
  String get appIconBlue => '蓝色';

  @override
  String get appIconSky => '天蓝';

  @override
  String get appIconPurple => '紫色';

  @override
  String get appIconPink => '粉色';

  @override
  String get appIconRed => '红色';

  @override
  String get appIconOrange => '橙色';

  @override
  String get appIconYellow => '黄色';

  @override
  String get appIconGreen => '绿色';

  @override
  String get appIconFailed => '无法更换应用图标';

  @override
  String get appIconAndroidNote =>
      '桌面启动器可能需要一点时间才显示新图标，桌面上的 Absorb 快捷方式可能需要重新添加。';

  @override
  String startMinTimer(int minutes) {
    return '启动 $minutes 分钟定时器';
  }

  @override
  String get editServerAddressField => '服务器地址';

  @override
  String get cardBackgroundSolid => '纯色';

  @override
  String get cardBackgroundTonal => '色调';

  @override
  String get watchVersionMismatchTitle => '手表与手机版本不一致';

  @override
  String get keyboardShortcuts => '键盘快捷键';

  @override
  String get shortcutPlayPause => '播放或暂停';

  @override
  String get shortcutSkip => '快退或快进';

  @override
  String get shortcutChapter => '上一章或下一章';

  @override
  String get shortcutTabs => '切换标签页';

  @override
  String get shortcutSearch => '搜索';

  @override
  String get shortcutBack => '返回';

  @override
  String get shortcutKeysPlayPause => '空格';

  @override
  String shortcutKeysSkip(String mod) {
    return '$mod + 左方向键或右方向键';
  }

  @override
  String shortcutKeysChapter(String mod) {
    return '$mod + Shift + 左方向键或右方向键';
  }

  @override
  String shortcutKeysTabs(String mod) {
    return '$mod + 1 到 5';
  }

  @override
  String shortcutKeysSearch(String mod) {
    return '$mod + F';
  }

  @override
  String shortcutKeysSettings(String mod) {
    return '$mod + 逗号';
  }

  @override
  String get shortcutKeysBack => 'Alt + 左方向键或鼠标返回键';

  @override
  String get watchVersionOlderBody =>
      '手表上的 Absorb 版本低于手机。请在手表应用设置中开启自动更新，或安装新版手表应用。';

  @override
  String get watchVersionNewerBody =>
      '手表上的 Absorb 版本高于手机。请更新手机上的 Absorb 使两者一致。';

  @override
  String get cardBackgroundHydroDip => '水染';

  @override
  String get cardBackgroundSoak => '浸润';

  @override
  String get cardBackgroundSoakIn => '渐进浸润';

  @override
  String get cardSwipeStyle => '卡片滑动样式';

  @override
  String get cardSwipeStyleClassic => '经典';

  @override
  String get cardSwipeStyleCarousel => '轮播';

  @override
  String get cardSwipeStyleStack => '堆叠';

  @override
  String get cardDismissStyle => '卡片移除样式';

  @override
  String get cardDismissStyleClassic => '甩出';

  @override
  String get cardDismissStyleCarousel => '抽走';

  @override
  String get cardDismissStyleStack => '下沉';

  @override
  String get adminUsersPickLibrary => '请至少选择一个媒体库，或开启“访问全部媒体库”';

  @override
  String get ebookSaveNarratedBody =>
      '该 EPUB 内嵌了朗读音轨，完整文件较大。仅文本只保存书的文字和图片，体积小很多。';

  @override
  String get ebookSaveTextOnly => '仅文本';

  @override
  String get ebookSaveWithNarration => '含朗读';

  @override
  String get boLibraryVisibilityTitle => '资料库可见性';

  @override
  String get boLibraryVisibilityIntro =>
      '可在这里隐藏某个资料库，它仍会出现在资料库列表、搜索和自身页面中。该设置保存在账号上，网页版也会同步。';

  @override
  String get boLibraryVisibilityShelves => '书架';

  @override
  String get boLibraryVisibilityShelvesDesc => '继续阅读、继续收听、系列下一本和发现新内容。';

  @override
  String get boLibraryVisibilitySeries => '系列';

  @override
  String get boLibraryVisibilitySeriesDesc => '系列页面。跨资料库的系列会保留仍显示的资料库中的书。';

  @override
  String get boLibraryVisibilityStats => '统计';

  @override
  String get boLibraryVisibilityStatsDesc =>
      '统计、阅读记录和年度回顾。阅读仍会被记录，重新显示该资料库后数据会回来。';

  @override
  String get boLibraryVisibilitySaveFailed => '无法保存资料库可见性';

  @override
  String get readAlongPaused => '已暂停';

  @override
  String get readAlongPausedHint => '会保留当前进度，继续后接着读。';

  @override
  String get readAlongPause => '暂停';

  @override
  String get readAlongResume => '继续';

  @override
  String boQuickMatchStillRunning(int count) {
    return '服务器仍在匹配（$count）';
  }

  @override
  String get boQuickMatchBusy => '服务器上等待匹配的任务过多，请等部分完成后再试。';

  @override
  String get boNotifyStoryGuides => '故事导读';

  @override
  String get boNotifyStoryGuidesDesc => '你开始生成的故事导读就绪或失败时通知。';

  @override
  String get boNotifyBulkActions => '批量操作';

  @override
  String get boNotifyBulkActionsDesc => '你发起的批量操作在你离开后完成、停止，或因重启而中断时通知。';

  @override
  String get boEmailSendTextOnly => '发送仅文本 EPUB，不含朗读';

  @override
  String get boPasswordSessionTitle => '登录后继续';

  @override
  String get boPasswordSessionBody =>
      'BookOrbit 不允许用 API Key 执行该操作。登录一次，Absorb 会为下次保留这次登录。';

  @override
  String get boPasswordSessionSignIn => '登录';

  @override
  String boPasswordSessionWith(String provider) {
    return '使用 $provider 登录';
  }

  @override
  String get boPasswordSessionWrongPassword => '密码不正确';

  @override
  String get boPasswordSessionOtherAccount => '这是另一个账号';

  @override
  String get boPasswordSessionFailed => '登录失败';

  @override
  String get boPasswordSessionNoMethods => '该服务器没有可用于登录的密码或单点登录方式';

  @override
  String get boPasswordSessionUsed => '正在使用密码登录状态';

  @override
  String boPasswordSessionUsedWith(String provider) {
    return '正在使用 $provider 登录状态';
  }

  @override
  String get boPasswordSessionNeeded => '此操作需要密码登录';

  @override
  String get coverNotSavedYet => '点按“保存”后使用该封面';

  @override
  String get tvSignInTitle => '用手机登录';

  @override
  String get tvSignInStep1 => '用手机摄像头对准此二维码';

  @override
  String get tvSignInStep2 => '点“在 Absorb 中打开”，然后点“登录电视”';

  @override
  String get tvSignInNeedsPhone => '手机上的 Absorb 需要已登录，并与这台电视连接同一 Wi-Fi。';

  @override
  String get tvSignInHere => '改为在电视上登录';

  @override
  String get tvSignInNoNetwork => '这台电视未连接网络。请连接 Wi-Fi 后用手机登录。';

  @override
  String get tvSignInRetry => '重试';

  @override
  String get tvHomeEmpty => '暂无继续收听的内容。去媒体库或搜索里找一本书，它会出现在这里。';

  @override
  String get signInTvTitle => '登录电视';

  @override
  String get signInTvKeyNote =>
      '电视会获得一个名为 Absorb TV 的专属 API 密钥，之后可在“API 密钥”中删除。';

  @override
  String get signInTvPasswordNote => '输入密码为电视登录。密码会直接发送到电视，不会保存在这台手机上。';

  @override
  String get signInTvButton => '登录电视';

  @override
  String get signInTvDone => '电视已登录';

  @override
  String get signInTvNotSignedIn => '请先在这台手机上登录，然后重新扫描电视上的二维码。';

  @override
  String get signInTvRefused => '电视拒绝了这次请求。请重新扫描电视上的二维码。';

  @override
  String get signInTvBusy => '电视正在登录中';

  @override
  String get signInTvNoAnswer => '电视没有响应';

  @override
  String get signInTvUnreachable => '无法连接电视。请确认这台手机与电视在同一 Wi-Fi。';

  @override
  String get signInTvFailed => '电视登录失败';

  @override
  String get signInTvKeyFailed => '无法为电视创建密钥';

  @override
  String get signInTvKeyName => 'Absorb TV';

  @override
  String signInTvAs(String server, String username) {
    return '$server（$username）';
  }

  @override
  String get tvHome => '首页';

  @override
  String get tvLibrary => '媒体库';

  @override
  String get tvSearch => '搜索';

  @override
  String get tvLibraries => '媒体库';

  @override
  String get tvSortAdded => '最近添加';

  @override
  String get tvSortTitle => '标题';

  @override
  String get tvSortAuthor => '作者';

  @override
  String get tvSortListened => '最近收听';

  @override
  String get tvNothingHere => '空空如也';

  @override
  String get tvSearchHint => '搜索此媒体库';

  @override
  String get tvPlay => '播放';

  @override
  String get tvContinue => '继续';

  @override
  String get tvNoAudio => '无音频';

  @override
  String get tvSignedInAs => '已登录';

  @override
  String get tvSignOut => '退出登录';

  @override
  String tvBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
      one: '1 本书',
    );
    return '$_temp0';
  }

  @override
  String get tvNowPlayingHint => '长按 OK 打开';

  @override
  String get tvStartOver => '从头开始';

  @override
  String get tvFinished => '已完成';

  @override
  String tvNarratedBy(String name) {
    return '朗读者：$name';
  }

  @override
  String tvTimeLeft(String time) {
    return '剩余 $time';
  }

  @override
  String get tvNightMode => '夜间模式';

  @override
  String get tvAccounts => '账号';

  @override
  String get tvLayoutHint => '长按 OK 拿起按钮，用上下键移动，再按 OK 放下';

  @override
  String get tvRead => '阅读';

  @override
  String get tvRefreshed => '已与服务器同步';

  @override
  String get tvStop => '停止';

  @override
  String tvSignOutQuestion(String name) {
    return '在这台电视上退出 $name？';
  }

  @override
  String get tvBooks => '图书';

  @override
  String get tvLists => '列表';

  @override
  String get tvMoreInSeries => '系列中的更多';

  @override
  String get tvPlayback => '播放';

  @override
  String tvSkipBack(int seconds) {
    return '后退 $seconds 秒';
  }

  @override
  String tvSkipForward(int seconds) {
    return '前进 $seconds 秒';
  }

  @override
  String get tvSleep => '睡眠';

  @override
  String get tvRewindOff => '恢复播放时不回退';

  @override
  String get tvAutoSleepOn => '自动睡眠定时已开启';

  @override
  String get tvAutoSleepOff => '自动睡眠定时已关闭';

  @override
  String get tvAutoNightOff => '睡眠定时器运行时不开夜间模式';

  @override
  String get tvAutoNightHint => '睡眠定时器运行时，遥控器静止达到设定时长后开启夜间模式。';

  @override
  String tvDefaultSpeed(String speed) {
    return '新书默认速度 ${speed}x';
  }

  @override
  String tvRewindOnResume(int seconds) {
    return '恢复播放时回退 $seconds 秒';
  }

  @override
  String tvSleepDefault(int minutes) {
    return '睡眠定时 $minutes 分钟';
  }

  @override
  String tvAutoSleepFrom(String time) {
    return '从 $time 起';
  }

  @override
  String tvAutoSleepUntil(String time) {
    return '到 $time 止';
  }

  @override
  String tvAutoNightAfter(int minutes) {
    return '$minutes 分钟后开启夜间模式';
  }

  @override
  String get tvLoginTitle => '在此电视上登录';

  @override
  String get tvLoginServerHint => '服务器地址，例如 192.168.1.10:13378';

  @override
  String get tvLoginUsername => '用户名';

  @override
  String get tvLoginFillIn => '请输入服务器地址和用户名';

  @override
  String tvPodcastCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个播客',
      one: '1 个播客',
    );
    return '$_temp0';
  }

  @override
  String get tvPodcastDetails => '播客详情';

  @override
  String get settingsGroupSpeed => '速度';

  @override
  String get settingsGroupSkipping => '跳章';

  @override
  String get settingsGroupRewind => '恢复播放回退';

  @override
  String playbackSummary(String speed, int back, int forward) {
    return '${speed}x，后退 $back 秒，前进 $forward 秒';
  }

  @override
  String get settingsGroupApp => '应用';

  @override
  String get settingsGroupLook => '外观';

  @override
  String get settingsGroupColor => '颜色';

  @override
  String get settingsGroupCoversAndText => '封面与文字';

  @override
  String get settingsGroupGoals => '目标';

  @override
  String get settingsGroupCharts => '图表';

  @override
  String get settingsGroupPlayer => '播放器';

  @override
  String get settingsGroupQueue => '队列';

  @override
  String get settingsGroupLockScreen => '通知与锁屏';

  @override
  String get settingsGroupSorting => '排序';

  @override
  String get settingsGroupSleepTriggers => '摇晃与按键';

  @override
  String get settingsGroupSleepEnd => '定时结束之后';

  @override
  String get settingsGroupSleepSchedule => '计划';

  @override
  String get settingsGroupDownloading => '下载';

  @override
  String get settingsGroupAutoDownloads => '自动下载';

  @override
  String get settingsGroupStorage => '存储';

  @override
  String get settingsGroupBrowsing => '浏览';

  @override
  String get settingsGroupBadges => '徽标与按钮';

  @override
  String get settingsGroupLibraries => '媒体库';

  @override
  String get settingsGroupHelp => '帮助';

  @override
  String get settingsGroupContact => '联系我们';

  @override
  String get settingsGroupLogs => '日志';

  @override
  String get settingsGroupConnection => '连接';

  @override
  String get settingsGroupTools => '工具';

  @override
  String get trueCoverColorsLabel => '真实封面颜色';

  @override
  String get trueCoverColorsSubtitle => '让每本书的颜色贴近其封面，而不是柔化处理';

  @override
  String get sectionGeneral => '通用';

  @override
  String get settingsGroupGlow => '辉光';

  @override
  String get settingsGroupStyle => '背景';

  @override
  String get settingsGroupPlayerCard => '播放器卡片';

  @override
  String get settingsClassicWording => '经典播放用语';

  @override
  String get settingsClassicWordingOnSubtitle => '使用“播放”“正在播放”“已完成”这类说法';

  @override
  String get settingsClassicWordingOffSubtitle => '使用“收听”“正在收听”“已完成”这类说法';

  @override
  String get settingsLockRotation => '锁定屏幕旋转';

  @override
  String get settingsLockRotationOnSubtitle => '屏幕保持竖屏';

  @override
  String get settingsLockRotationOffSubtitle => '屏幕可随设备旋转';

  @override
  String get settingsDuckInterruptions => '短暂中断时降低音量';

  @override
  String get settingsDuckInterruptionsOnSubtitle => '收到通知或提示时降低音量而非暂停';

  @override
  String get settingsDuckInterruptionsOffSubtitle => '收到通知或提示时暂停播放';

  @override
  String get settingsAutoDownloadSeries => '自动下载系列';

  @override
  String get settingsAutoDownloadSeriesOnSubtitle => '开始播放系列中的一本书时，自动下载后续书籍';

  @override
  String get settingsAutoDownloadSeriesOffSubtitle => '在系列菜单中自行开启系列下载';

  @override
  String get backgroundLabel => '背景';

  @override
  String get expressiveShapesLabel => 'Expressive 形状';

  @override
  String get expressiveShapesOnSubtitle => '更圆润的形状，按下时会回弹';

  @override
  String get expressiveShapesOffSubtitle => '标准按钮与形状';

  @override
  String get backgroundPlain => '纯色';

  @override
  String get glowStrengthLabel => '辉光强度';

  @override
  String get appColorLabel => '应用颜色';

  @override
  String get appColorSoftCover => '柔和封面色';

  @override
  String get appColorTrueCover => '真实封面色';

  @override
  String get appColorMine => '自定义颜色';

  @override
  String get appColorSoftCoverDescription => '跟随当前播放书籍的封面，并做柔和处理';

  @override
  String get appColorTrueCoverDescription => '跟随当前播放书籍的封面，贴近其真实颜色';

  @override
  String get appColorMineDescription => '使用你选定的单一颜色，不随播放内容变化';

  @override
  String get keepPlayingWithOtherAudio => '与其他音频同时播放';

  @override
  String get keepPlayingWithOtherAudioOnSubtitle => '其他应用开始播放音频时继续播放';

  @override
  String get keepPlayingWithOtherAudioOffSubtitle => '其他应用开始播放音频时暂停';

  @override
  String get iconColorsLabel => '图标颜色';

  @override
  String get iconColorsSubtitle => '使用应用强调色显示统计和设置中的图标。';

  @override
  String get appColorCover => '封面色';

  @override
  String get appColorCoverDescription => '跟随正在播放书籍的封面，色调强度决定显示多少封面颜色';

  @override
  String get bookDockJoinTitle => '新建图书还是加入已有图书？';

  @override
  String get bookDockJoinHint => '加入已有图书时，此文件会作为另一种格式放入该图书的文件夹。';

  @override
  String get bookDockJoinNewBook => '添加为新图书';

  @override
  String get bookDockJoinSameIsbn => '相同 ISBN';

  @override
  String get bookDockJoinSameTitle => '书名与作者相同';

  @override
  String get bookDockJoinLooksSame => '看起来是同一本书';

  @override
  String bookDockJoinSearch(String library) {
    return '搜索 $library';
  }

  @override
  String get bookDockJoinSearchFailed => '无法搜索此媒体库';

  @override
  String get bookDockJoinNoMatch => '没有匹配的图书';

  @override
  String bookDockJoined(String title) {
    return '已作为另一种格式添加到 $title';
  }

  @override
  String get breqHoldForReview => '保留待审核';

  @override
  String get breqHoldForReviewHint => '先等待你检查，而不是直接加入媒体库';

  @override
  String get breqGrabbedHeld => '下载已开始。它会等待你检查';

  @override
  String get boSettingsSaved => '设置已保存';

  @override
  String get boDestinationNone => '无';

  @override
  String get boDestinationPick => '选择媒体库';

  @override
  String get boReqSettingsTitle => '请求设置';

  @override
  String get boReqSettingsSubtitle => '下载、检查以及请求的去向';

  @override
  String get boReqAutoSection => '自动下载';

  @override
  String get boReqAutoGrab => '无需询问即下载';

  @override
  String get boReqAutoGrabHint => '请求获批后，BookOrbit 会直接选用它找到的最佳资源，无需人工挑选';

  @override
  String boReqAutoGrabScore(int score) {
    return '自动下载的最低评分：$score';
  }

  @override
  String get boReqAutoRetry => '某个资源失败时尝试下一个';

  @override
  String boReqAttempts(int count) {
    return '每个请求的尝试次数：$count';
  }

  @override
  String get boReqSearchSection => '重新查找';

  @override
  String get boReqAutoSearch => '找不到时继续查找';

  @override
  String get boReqAutoSearchHint => '仅在开启「无需询问即下载」时生效';

  @override
  String boReqSearchInterval(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '每 $hours 小时查找一次',
      one: '每小时查找一次',
    );
    return '$_temp0';
  }

  @override
  String boReqSearchMaxAge(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days 天后停止查找',
      one: '1 天后停止查找',
    );
    return '$_temp0';
  }

  @override
  String get boReqVerifySection => '检查下载';

  @override
  String get boReqVerify => '对照请求检查下载';

  @override
  String get boReqVerifyHint => '匹配不佳的下载会留在图书坞中，而不会直接加入媒体库';

  @override
  String boReqVerifyThreshold(int percent) {
    return '入库所需的匹配度：$percent%';
  }

  @override
  String get boReqFormatsSection => '包含多种格式的下载';

  @override
  String get boReqFormatsAll => '保留所有格式';

  @override
  String get boReqFormatsPreferred => '仅保留首选格式';

  @override
  String get boReqDestSection => '请求的去向';

  @override
  String get boReqDestHint => '在没有人手动为请求选择媒体库时使用';

  @override
  String get boReqDestEbooks => '电子书';

  @override
  String get boReqDestAudiobooks => '有声书';

  @override
  String get boReqProfilesNote => '资源配置需在 BookOrbit 网页端进行。';

  @override
  String get boDockSettingsTitle => '图书坞设置';

  @override
  String get boDockSettingsSubtitle => '文件进入图书坞后的处理方式';

  @override
  String get boDockPaused => '暂停图书坞';

  @override
  String get boDockPausedHint => '关闭前将停止接收和添加文件';

  @override
  String get boDockFolder => '服务器上的文件夹';

  @override
  String get boDockLookUp => '在线查找详情';

  @override
  String get boDockLookUpHint => '文件到达时自动搜索其详情';

  @override
  String get boDockAutoSection => '自动入库';

  @override
  String get boDockAutoFile => '无需询问即添加匹配良好的文件';

  @override
  String get boDockAutoFileHint => '关闭时，所有文件都会在图书坞中等待你手动添加';

  @override
  String boDockAutoThreshold(int percent) {
    return '所需匹配度：$percent%';
  }

  @override
  String get boDockAutoLibrary => '未指定目标时的媒体库';

  @override
  String get boDockAutoLibraryNone => '无，等待你处理';

  @override
  String get boDockModeSection => '使用的详情';

  @override
  String get boDockModeSafe => '优先使用在线找到的详情，其余沿用文件自身信息';

  @override
  String get boDockModeFound => '仅使用在线找到的详情';

  @override
  String get boDockModeFile => '仅使用文件自身详情';

  @override
  String get boDockModeFileHint => '无论匹配如何都会添加所有就绪的文件';

  @override
  String get boDockUnsortedSection => '未归属媒体库的文件';

  @override
  String get boDockAutoJoin => '加入匹配的图书';

  @override
  String get boDockAutoJoinHint => '仅当 ISBN、ASIN 或提供方 ID 相同时。仅凭书名和作者不会加入。';

  @override
  String get boDockKeepOriginal => '保留原始文件';

  @override
  String get boDockKeepOriginalHint => '将文件留在图书坞的文件夹中，适用于仍在做种的下载客户端';

  @override
  String get upcomingReleasesBulkRescanDates => '重新扫描日期';

  @override
  String upcomingReleasesBulkDatesChecked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已检查 $count 个日期',
      one: '已检查 1 个日期',
    );
    return '$_temp0';
  }

  @override
  String upcomingReleasesBulkDatesFailed(int count) {
    return '$count 个失败';
  }

  @override
  String get audibleSeriesBulkAddUpcoming => '添加到即将上架';

  @override
  String audibleSeriesBulkAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 个添加到即将上架',
      one: '已将 1 个添加到即将上架',
    );
    return '$_temp0';
  }

  @override
  String get deleteFinishedElsewhere => '在其他地方听完时也删除';

  @override
  String get deleteFinishedElsewhereSubtitle => '在网页端或其他设备上听完后，删除对应的下载';

  @override
  String lpDeletedFinishedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已删除 $count 个在其他地方听完的下载',
    );
    return '$_temp0';
  }

  @override
  String get lyricsMaxLines => '显示的行数';

  @override
  String get chapterBarrierSubtitle => '不回退到当前章节开头之前';

  @override
  String get lyricsFullCoverHint => '运行时在封面位置显示转录文本，能容纳多少行就显示多少行。';

  @override
  String yirLoadFailed(int year) {
    return '无法加载 $year 年的统计';
  }

  @override
  String get lyricsFullCover => '使用整张封面';

  @override
  String yirNothing(int year) {
    return '$year 年还没有记录';
  }

  @override
  String get searchExitOnOpen => '打开后退出搜索';

  @override
  String get searchExitOnOpenOnSubtitle => '在媒体库搜索结果中点击有声书后自动退出搜索并返回书籍网格';

  @override
  String get searchExitOnOpenOffSubtitle => '关闭后保留搜索结果，返回媒体库时仍在搜索界面';

  @override
  String get appShellDockTab => '图书坞';

  @override
  String get lpFinishedOnAnotherDevice => '已在另一台设备上听完';

  @override
  String bookDockBulkFiled(int count, String library) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 个文件添加到 $library',
      one: '已将 1 个文件添加到 $library',
    );
    return '$_temp0';
  }

  @override
  String bookDockBulkFiledSome(int added, int total, String library) {
    return '已将 $total 个中的 $added 个添加到 $library';
  }

  @override
  String bookDockBulkUsedFound(int used, int total) {
    return '已对 $total 个中的 $used 个使用找到的详情';
  }

  @override
  String bookDockBulkLookingUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在查询 $count 个文件的详情',
      one: '正在查询 1 个文件的详情',
    );
    return '$_temp0';
  }

  @override
  String bookDockBulkRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '这将从服务器上删除 $count 个文件。',
      one: '这将从服务器上删除 1 个文件。',
    );
    return '$_temp0';
  }

  @override
  String bookDockBulkRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已从图书坞移除 $count 个文件',
      one: '已从图书坞移除 1 个文件',
    );
    return '$_temp0';
  }

  @override
  String bookDockBulkRemovedSome(int removed, int total) {
    return '已从图书坞移除 $total 个中的 $removed 个';
  }

  @override
  String get startWithWindowsLabel => '随 Windows 启动';

  @override
  String get startWithWindowsSubtitle => '登录此电脑时自动打开应用';

  @override
  String get startWithWindowsFailed => '无法在 Windows 中更改此设置';

  @override
  String readerFontNewerVersion(String name) {
    return '有新版本可用：$name';
  }

  @override
  String get readerFontGetNewer => '获取新版本';

  @override
  String get syncFirstTitle => '你的服务器上已有设置';

  @override
  String get syncFirstBody =>
      '另一台设备已为此账号同步了设置。要下载到这台设备，还是用这台设备的设置替换？替换会同时更改所有已同步设备上的设置。';

  @override
  String get syncFirstDownload => '下载';

  @override
  String get syncFirstUseDevice => '使用此设备';

  @override
  String get syncHistoryTitle => '此前的设置';

  @override
  String get syncHistoryBody => '同步更改设置前，此设备会保留一份原设置，方便你回退。列表、笔记和划线不包含在内。';

  @override
  String get syncHistoryKeep => '保留的副本数';

  @override
  String get syncHistoryEmpty => '暂无保留的副本';

  @override
  String get syncHistoryBeforeSync => '同步前';

  @override
  String get syncHistoryBeforeDownload => '下载前';

  @override
  String get syncHistoryBeforeGoBack => '回退前';

  @override
  String get syncHistoryGoBack => '回退';

  @override
  String get syncHistoryGoBackTitle => '回退到这些设置？';

  @override
  String syncHistoryGoBackBody(String when) {
    return '此设备将回退到 $when 时的设置，其他设备会在下次同步时获取这些设置。';
  }

  @override
  String get syncHistoryRestored => '设置已恢复';

  @override
  String get signInTvSameKeyNote => '电视会使用与此手机相同的密钥登录。';

  @override
  String get tvOpenInReader => '在阅读器中打开';

  @override
  String get settingsAutoDownloadShows => '自动下载播客';

  @override
  String get settingsAutoDownloadShowsOnSubtitle => '开始播放某单集后，自动下载该播客的后续单集';

  @override
  String get settingsAutoDownloadShowsOffSubtitle => '在各播客的单集列表中自行开启下载';

  @override
  String get repairGroupLabel => '修复';

  @override
  String get repairTitle => '书库与正在收听修复';

  @override
  String get repairSubtitle => '检查失效卡片、迁移进度、重扫与清理重复音轨';

  @override
  String get repairScreenIntro => '检查并修复服务器已删除的「正在收听」卡片，或由管理员重扫书库 / 清理重复音轨。';

  @override
  String get repairAbsorbingSection => '检查失效收听卡片';

  @override
  String get repairAbsorbingDesc =>
      '检查「正在收听」中的书在服务器上是否仍存在。失效条目可把旧进度映射到同名新书并删除旧卡。';

  @override
  String get repairCheckNow => '扫描正在收听中的内容';

  @override
  String get repairScanning => '正在扫描…';

  @override
  String get repairNoMissing => '没有发现失效条目';

  @override
  String get repairScanFailed => '检查失败，请确认网络与服务器连接';

  @override
  String get repairMissingBadge => '服务器上已不存在';

  @override
  String get repairUnknownBook => '未知书籍';

  @override
  String repairOldTracks(Object count) {
    return '旧条目：$count 条音轨';
  }

  @override
  String repairProgressAt(Object current, Object total) {
    return '当前进度 $current / $total';
  }

  @override
  String get repairNewCandidate => '发现同名新条目';

  @override
  String get repairNoCandidateHint => '未找到同书名（标题+副标题）与同作者、或同目录 path 的有效新条目';

  @override
  String get repairMigrateButton => '迁移旧进度到新条目并删除旧卡';

  @override
  String get repairRemoveCardOnly => '仅删除旧卡';

  @override
  String get repairMigrationNote =>
      '旧进度会按音轨 inode 映射到新条目并写入服务器，随后从「正在收听」删除旧卡。书签（同样按 inode 映射）、电子书阅读进度与标注、已下载文件也会一并迁移，音频文件不会被删除。';

  @override
  String repairMigratedToast(Object title) {
    return '已迁移进度并替换为《$title》';
  }

  @override
  String get repairRemovedToast => '已删除失效旧卡';

  @override
  String get repairMigrating => '正在迁移…';

  @override
  String repairMigratedMapped(Object newTime, Object oldTime) {
    return '进度已从 $oldTime 映射为 $newTime';
  }

  @override
  String get repairLaterHint => '可稍后在「设置 → 高级 → 书库与正在收听修复」中处理';

  @override
  String get repairAdminSection => '强制重新扫描（ABS 管理员）';

  @override
  String get repairAdminOnlyHint => '需要 ABS 管理员账号；以下强制重新扫描与清理重复音轨功能已禁用。';

  @override
  String get repairScanLibraryTitle => '重新扫描当前书库';

  @override
  String get repairScanLibrarySubtitle =>
      '服务器会重新检查这些书的文件夹，发现音频文件增删、改名或元数据变化时，更新音轨、章节、总时长和书籍信息；没有变化则不改动。不会删除条目、改动收听进度或清除已有的重复音轨记录（重复音轨请用下方原位重建）。';

  @override
  String get repairScanLibraryStarted => '已请求强制扫描书库';

  @override
  String get repairScanBookTitle => '扫描选择书籍';

  @override
  String get repairScanBookSubtitle => '对选中的书执行单条强制扫描';

  @override
  String repairScanBookStarted(Object title) {
    return '已请求重新扫描《$title》';
  }

  @override
  String get repairScanBookFailed => '单书扫描请求失败';

  @override
  String repairScanBookConfirmTitle(Object title) {
    return '扫描《$title》？';
  }

  @override
  String get repairScanBookConfirmBody =>
      '将对这本书请求服务器重新扫描（ABS 的强制扫描接口）。不会删除条目，也不会改动收听进度；扫描完成后会刷新检查结果。';

  @override
  String get repairNoLibrary => '请先选择一个书库';

  @override
  String get repairRebuildSection => '清理重复音轨（ABS 管理员·高级）';

  @override
  String get repairRebuildDesc =>
      '清除重复的音轨记录，并让服务器重新扫描以修正章节和总时长。条目 ID、收听进度、书签、电子书进度和已下载文件都会保留；只能清理带有文件标识（inode）的重复音轨，若没有符合条件的记录，只给出提示，不会修改任何数据。';

  @override
  String get repairRebuildPick => '选择书籍并清理…';

  @override
  String get repairRebuildConfirmTitle => '清理重复音轨？';

  @override
  String repairRebuildDuplicateFound(Object extra, Object groups) {
    return '检测到 $groups 组重复音轨（多出 $extra 条记录）';
  }

  @override
  String get repairRebuildNoDuplicates => '未检测到重复音轨记录';

  @override
  String get repairContinue => '继续';

  @override
  String get repairRebuildLoadingItem => '正在读取书籍详情…';

  @override
  String repairRebuildFailed(Object error) {
    return '清理失败：$error';
  }

  @override
  String get repairRebuildSuccessTitle => '清理完成';

  @override
  String get repairPickTitle => '选择书籍';

  @override
  String get repairPickSearch => '搜索书名或作者';

  @override
  String get repairPickEmpty => '没有找到书籍';

  @override
  String get repairPickLoading => '正在加载…';

  @override
  String get repairPickLoadFailed => '加载书库列表失败';

  @override
  String repairDuplicateCount(Object groups) {
    return '检测到 $groups 组重复音轨';
  }

  @override
  String repairTrackCount(Object count) {
    return '$count 条音轨';
  }

  @override
  String get repairOldItemIdLabel => '旧 ID';

  @override
  String get repairNewItemIdLabel => '新 ID';

  @override
  String get repairClose => '关闭';

  @override
  String get repairRemoveConfirmBody => '将这张失效旧卡从「正在收听」删除，不会改动其他书籍。';

  @override
  String get repairMatchByPath => '同一目录 path';

  @override
  String get repairMatchByTitleAuthor => '同书名 + 同作者';

  @override
  String repairMultiCandidateHint(Object count) {
    return '匹配到 $count 个有效条目，请选择要迁移到的目标';
  }

  @override
  String get repairPickAbsorbingSection => '正在收听';

  @override
  String get repairPickOtherSection => '其他书籍';

  @override
  String get repairPickAllSection => '全部书籍';

  @override
  String repairExtraBookmarks(Object count) {
    return '书签 $count 条';
  }

  @override
  String get repairExtraEbookProgress => '电子书阅读进度';

  @override
  String repairExtraEbookAnnotations(Object count) {
    return '电子书标注 $count 条';
  }

  @override
  String get repairNotScannedHint => '尚未扫描，点击上方按钮检查当前正在收听中的内容在服务器上是否仍然存在。';

  @override
  String get repairScanAbsorbingTitle => '扫描正在收听';

  @override
  String repairScanAbsorbingStarted(Object count) {
    return '已请求重新扫描 $count 本正在收听的书籍';
  }

  @override
  String repairScanAbsorbingPartial(Object failed, Object ok) {
    return '已请求重新扫描 $ok 本，$failed 本失败';
  }

  @override
  String get repairScanAbsorbingFailed => '扫描请求失败（需要管理员权限或服务器不可达）';

  @override
  String get repairScanAbsorbingEmpty => '「正在收听」中没有可扫描的书籍';

  @override
  String get repairExtraDownload => '本地下载';

  @override
  String get repairDownloadInProgress => '该书正在下载中，请等待下载完成或取消下载后再操作。';

  @override
  String repairCandidateConfirmTitle(Object title) {
    return '确认迁移到《$title》？';
  }

  @override
  String get repairCandidateConfirmHint =>
      '请再次确认目标条目确实是同一本书：确认后会把旧进度、书签与阅读进度写入该条目，并从「正在收听」移除旧卡。';

  @override
  String get repairCandidateConfirmButton => '确认迁移';

  @override
  String get repairRebuildConfirmTitleInPlace => '清理重复音轨（不删除条目）？';

  @override
  String get repairRebuildConfirmBodyInPlace =>
      '将执行清理：\n1. 通过官方音轨接口移除重复的音轨记录；\n2. 重新扫描该条目，让服务器重算章节与总时长；\n3. 按新时间线重映射收听进度与书签。\n条目 ID、书签、电子书进度与已下载文件都会保留，音频文件不会被删除。';

  @override
  String get repairRebuildInPlaceConfirmAgainTitle => '再次确认清理？';

  @override
  String get repairRebuildInPlaceConfirmAgainBody =>
      '将移除重复音轨记录并重新扫描，修正章节与总时长，按新时间线重映射收听进度与书签；不会删除条目或音频文件。';

  @override
  String get repairRebuildInPlaceButton => '确认清理';

  @override
  String get repairRebuildStepInPlace => '正在移除重复音轨…';

  @override
  String get repairRebuildStepInPlaceScan => '正在重新扫描以修正章节与时长…';

  @override
  String get repairItemIdLabel => '条目 ID';

  @override
  String repairRebuildInPlaceSuccessBody(Object tracks) {
    return '已清理重复音轨（现有 $tracks 条），条目 ID、收听进度与书签保持不变，音频文件未被删除。';
  }

  @override
  String get repairRebuildUnavailableTitle => '无法清理重复音轨';

  @override
  String get repairRebuildUnavailableBody =>
      '未检测到可按文件标识安全去重的重复音轨（可能没有重复记录，或重复记录缺少文件标识），因此未做任何修改。\n\n此功能不会删除条目或更换条目 ID；如确有需要，请先在服务器端处理文件后再重新扫描。';
}
