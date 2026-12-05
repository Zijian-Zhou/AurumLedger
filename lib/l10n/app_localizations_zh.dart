// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => '鎏金账本';

  @override
  String get navHome => '首页';

  @override
  String get navCalendar => '日历';

  @override
  String get navStats => '统计';

  @override
  String get navAssets => '资产';

  @override
  String get navMe => '我的';

  @override
  String get addEntry => '记一笔';

  @override
  String get editEntry => '编辑记录';

  @override
  String get expense => '支出';

  @override
  String get income => '收入';

  @override
  String get transfer => '转账';

  @override
  String get net => '结余';

  @override
  String get balance => '余额';

  @override
  String get refund => '退款';

  @override
  String get reimbursement => '报销';

  @override
  String get adjustment => '余额调整';

  @override
  String get cardRepayment => '信用卡还款';

  @override
  String get debtBorrowing => '借入';

  @override
  String get debtRepayment => '还款';

  @override
  String get today => '今天';

  @override
  String get yesterday => '昨天';

  @override
  String get recent => '最近记录';

  @override
  String get seeAll => '查看全部';

  @override
  String get noEntriesTitle => '还没有记录';

  @override
  String get noEntriesBody => '点击 + 记下第一笔';

  @override
  String get noResults => '没有匹配的记录';

  @override
  String get searchHint => '搜索备注、分类或账户';

  @override
  String get all => '全部';

  @override
  String get dailyAverage => '日均支出';

  @override
  String get account => '账户';

  @override
  String get category => '分类';

  @override
  String get date => '日期';

  @override
  String get note => '备注';

  @override
  String get notePlaceholder => '添加备注…';

  @override
  String get from => '转出';

  @override
  String get to => '转入';

  @override
  String get fee => '手续费';

  @override
  String get received => '到账金额';

  @override
  String get save => '保存';

  @override
  String get done => '完成';

  @override
  String get cancel => '取消';

  @override
  String get delete => '删除';

  @override
  String get edit => '编辑';

  @override
  String get duplicate => '再记一笔';

  @override
  String get confirm => '确定';

  @override
  String get deleteEntryTitle => '删除这笔记录？';

  @override
  String get deleteEntryBody => '余额会立即更新，系统会保留审计记录。';

  @override
  String get deleted => '已删除';

  @override
  String get saved => '已保存';

  @override
  String get duplicated => '已按今天再记一笔';

  @override
  String get enterAmount => '请输入金额';

  @override
  String get invalidExpression => '算式无效';

  @override
  String get chooseCategory => '请选择分类';

  @override
  String get needAccount => '请先添加一个账户';

  @override
  String get sameAccount => '转出和转入账户不能相同';

  @override
  String get enterReceived => '请输入到账金额';

  @override
  String get manage => '管理';

  @override
  String get noEntriesOnDay => '这天没有记录';

  @override
  String get week => '周';

  @override
  String get month => '月';

  @override
  String get year => '年';

  @override
  String get total => '合计';

  @override
  String get topCategories => '分类排行';

  @override
  String get trend => '趋势';

  @override
  String get noData => '这段时间还没有数据';

  @override
  String get average => '平均';

  @override
  String get netWorth => '净资产';

  @override
  String get assetsTotal => '资产';

  @override
  String get liabilities => '负债';

  @override
  String get addAccount => '添加账户';

  @override
  String get editAccount => '编辑账户';

  @override
  String get accounts => '账户';

  @override
  String get accountName => '账户名称';

  @override
  String get accountType => '账户类型';

  @override
  String get currency => '币种';

  @override
  String get openingBalance => '初始余额';

  @override
  String get currentBalance => '当前余额';

  @override
  String get adjustBalance => '调整余额';

  @override
  String get adjustBalanceHint => '将差额记为一笔可追溯的平账调整。';

  @override
  String get newBalance => '实际余额';

  @override
  String get archiveAccount => '归档账户';

  @override
  String get archiveAccountBody => '归档后账户将不再显示，历史记录会保留。';

  @override
  String get typeCash => '现金';

  @override
  String get typeBank => '银行账户';

  @override
  String get typeDebit => '借记卡';

  @override
  String get typeCredit => '信用卡';

  @override
  String get typeEWallet => '电子钱包';

  @override
  String get typeStoredValue => '储值卡';

  @override
  String get typeDebt => '借贷负债';

  @override
  String get otherCurrencies => '其他货币';

  @override
  String get netWorthRateMissing => '暂时获取不到汇率，其他货币尚未计入。点此重试';

  @override
  String get noAccounts => '还没有账户';

  @override
  String get ledgers => '账本';

  @override
  String get newLedger => '新建账本';

  @override
  String get ledgerName => '账本名称';

  @override
  String get rename => '重命名';

  @override
  String get categories => '分类管理';

  @override
  String get newCategory => '新建分类';

  @override
  String get editCategory => '编辑分类';

  @override
  String get categoryName => '名称';

  @override
  String get icon => '图标';

  @override
  String get color => '颜色';

  @override
  String get archiveCategory => '归档分类';

  @override
  String get archiveCategoryBody => '归档后不会出现在记账面板，历史记录不受影响。';

  @override
  String get appearance => '外观';

  @override
  String get theme => '主题';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get themeAmoled => '纯黑';

  @override
  String get language => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get hideAmounts => '隐藏金额';

  @override
  String get hideAmountsBody => '在屏幕上遮挡余额和金额';

  @override
  String get security => '数据与安全';

  @override
  String get securityBody => '所有数据仅保存在本机，使用 SQLCipher 加密数据库，不会上传。';

  @override
  String get webPreviewNote => '浏览器预览：数据仅保存在当前浏览器且未加密，请使用测试数据。';

  @override
  String get about => '关于';

  @override
  String get version => '版本';

  @override
  String get welcomeTitle => '认真记好每一笔。';

  @override
  String get welcomeBody => '离线、加密、精确到分的私人账本。';

  @override
  String get getStarted => '开始使用';

  @override
  String get setupLedgerTitle => '创建你的账本';

  @override
  String get setupAccountTitle => '添加第一个账户';

  @override
  String get setupAccountBody => '之后可以在「资产」中继续添加银行卡、钱包和负债。';

  @override
  String get defaultLedgerName => '日常账本';

  @override
  String get defaultAccountName => '银行卡';

  @override
  String get next => '下一步';

  @override
  String get finish => '开始记账';

  @override
  String get baseCurrency => '主货币';

  @override
  String get baseCurrencyHint => '所有金额统一按主货币显示和统计，之后也可以在\"账本\"里修改。';

  @override
  String get edited => '已编辑';

  @override
  String get switchLedger => '切换账本';

  @override
  String get thisMonth => '本月';

  @override
  String get transactions => '账单明细';

  @override
  String get calculator => '计算器';

  @override
  String get cannotDelete => '无法删除';

  @override
  String get required => '必填';

  @override
  String entriesCount(int count) {
    return '$count 笔';
  }

  @override
  String otherCurrencyNote(int count) {
    return '$count 笔记录等待汇率折算，暂未计入';
  }

  @override
  String feeAmount(String amount) {
    return '手续费 $amount';
  }

  @override
  String errorGeneric(String message) {
    return '操作未完成：$message';
  }

  @override
  String expenseOfPeriod(String period) {
    return '$period支出';
  }

  @override
  String incomeOfPeriod(String period) {
    return '$period收入';
  }

  @override
  String shareOfTotal(String percent) {
    return '占比 $percent';
  }

  @override
  String get trySample => '使用示例数据体验';

  @override
  String get custom => '自定义';

  @override
  String get dataSection => '数据';

  @override
  String get dataTitle => '导入与导出';

  @override
  String get dataTitleBody => '表格与完整备份';

  @override
  String get exportEntries => '导出账目';

  @override
  String get allTime => '全部';

  @override
  String get thisYear => '今年';

  @override
  String get exportCsv => 'CSV';

  @override
  String get exportExcel => 'Excel';

  @override
  String get plaintextWarning => '导出的文件没有加密，请妥善保管。';

  @override
  String get importEntries => '导入账目';

  @override
  String get importEntriesBody =>
      '从 CSV 或 Excel 导入到当前账本，自动识别列；本应用导出的文件可直接当模板用。';

  @override
  String get fullBackup => '完整备份';

  @override
  String get exportBackup => '导出备份';

  @override
  String get exportBackupBody => '所有账本、账户、分类、账目和设置，保存为一个 JSON 文件。';

  @override
  String get restoreBackup => '从备份恢复';

  @override
  String get restoreBackupBody => '会替换应用内的全部数据。';

  @override
  String get restoreConfirmTitle => '替换全部数据？';

  @override
  String restoreConfirmBody(int ledgers, int entries) {
    return '备份包含 $ledgers 个账本、$entries 条记录。应用内现有的全部数据都会被替换，且无法撤销。';
  }

  @override
  String get restore => '恢复';

  @override
  String get restored => '已从备份恢复';

  @override
  String savedFile(String name) {
    return '已保存 $name';
  }

  @override
  String get importHistory => '导入记录';

  @override
  String importSummary(int imported, int skipped) {
    return '导入 $imported 条 · 跳过 $skipped 条';
  }

  @override
  String get undo => '撤销';

  @override
  String get undone => '已撤销';

  @override
  String get undoImportTitle => '撤销这次导入？';

  @override
  String get undoImportBody => '这次导入新增的账目会全部删除。';

  @override
  String get importUndoConflict => '部分导入的账目之后被编辑或关联过，请先手动处理这些账目。';

  @override
  String get importTitle => '导入预览';

  @override
  String rowsInFile(int count) {
    return '$count 行';
  }

  @override
  String get statusReady => '可导入';

  @override
  String get statusDuplicate => '重复';

  @override
  String get statusUnsupported => '不支持';

  @override
  String get statusError => '有误';

  @override
  String get columns => '列对应';

  @override
  String get notUsed => '不使用';

  @override
  String get fieldId => '来源编号';

  @override
  String get fieldTime => '时间';

  @override
  String get fieldType => '类型';

  @override
  String get fieldAmount => '金额';

  @override
  String get fieldToAccountType => '转入账户类型';

  @override
  String get fieldToAccount => '转入账户';

  @override
  String get fieldToAmount => '到账金额';

  @override
  String get fieldParentCategory => '一级分类';

  @override
  String get dateOrder => '日期格式';

  @override
  String get dateOrderYmd => '年在前';

  @override
  String get dateOrderDmy => '日/月';

  @override
  String get dateOrderMdy => '月/日';

  @override
  String get dateOrderHint => '05/03 这类日期两种读法都说得通，请核对下面几行。';

  @override
  String get willCreate => '将新建';

  @override
  String importCommit(int count) {
    return '导入 $count 条';
  }

  @override
  String importDone(int count) {
    return '已导入 $count 条';
  }

  @override
  String get importMappingMissing => '请指定日期列和金额列。';

  @override
  String get importNothing => '没有可导入的新内容。';

  @override
  String get fileUnreadable => '无法读取这个文件，请使用 UTF-8 编码的 CSV 或 .xlsx。';

  @override
  String get backupInvalid => '这不是有效的鎏金账本备份文件。';

  @override
  String get fileTooLarge => '文件过大（上限 20 MB）。';

  @override
  String moreRows(int count) {
    return '……另外还有 $count 行';
  }

  @override
  String get exportThisRange => '导出这个区间';

  @override
  String get issueMissingDate => '缺少日期';

  @override
  String get issueBadDate => '无法识别日期';

  @override
  String get issueMissingAmount => '缺少金额';

  @override
  String get issueBadAmount => '无法识别金额';

  @override
  String get issueZeroAmount => '金额为零';

  @override
  String get issueUnknownType => '无法识别类型';

  @override
  String get issueUnsupportedType => '退款、报销和余额调整无法从表格导入，请使用完整备份。';

  @override
  String get issueMissingAccount => '缺少账户';

  @override
  String get issueMissingToAccount => '缺少转入账户';

  @override
  String get issueSameAccount => '转出和转入是同一个账户';

  @override
  String get issueCurrencyMismatch => '币种与账户不一致';

  @override
  String get issueMissingToAmount => '跨币种转账需要到账金额';

  @override
  String get issueBadFee => '无法识别手续费';

  @override
  String get issueUnsupportedMovement => '暂不支持这种信用卡或贷款资金往来';

  @override
  String get moreColumns => '更多列';

  @override
  String get addSubcategory => '子分类';

  @override
  String subcategoryOf(String name) {
    return '$name 的子分类';
  }

  @override
  String wholeCategory(String name) {
    return '$name（不细分）';
  }

  @override
  String get fxRateTitle => '汇率';

  @override
  String get fxUnavailableBody => '暂无该货币的汇率（离线）。请输入要使用的汇率，将按输入值保存。';

  @override
  String get fxLoading => '正在获取汇率…';

  @override
  String get fxUnavailable => '暂无汇率，点此输入';

  @override
  String get fxManual => '手动';

  @override
  String get fxLastKnown => '上次汇率，联网后更新';

  @override
  String get otherCurrenciesHint => '可选。记账时可以用这些货币，所有金额统一按主货币显示。';

  @override
  String get ledgerCurrencies => '货币设置';

  @override
  String baseChangeNote(String from, String to) {
    return '$from 将变为其他货币，所有账目会按各自日期的汇率重新折算为 $to。';
  }

  @override
  String get byCurrency => '按货币';

  @override
  String get enteredAmount => '原币金额';

  @override
  String get baseAmount => '主货币金额';

  @override
  String get fxOldRateTitle => '汇率较旧';

  @override
  String fxOldRateBody(String date) {
    return '暂时无法联网，只能使用 $date 的汇率，已超过 7 天。仍然保存？联网后会自动按当日汇率重新计算。';
  }

  @override
  String get moreCurrencies => '更多货币';

  @override
  String get iconGroupFood => '餐饮';

  @override
  String get iconGroupTransport => '出行';

  @override
  String get iconGroupShopping => '购物';

  @override
  String get iconGroupHome => '居家';

  @override
  String get iconGroupFun => '娱乐运动';

  @override
  String get iconGroupTravel => '旅行';

  @override
  String get iconGroupHealth => '健康美容';

  @override
  String get iconGroupFamily => '家庭人情';

  @override
  String get iconGroupLearning => '学习工作';

  @override
  String get iconGroupFinance => '收入金融';

  @override
  String get iconGroupOther => '其他';

  @override
  String get deleteLedgerTitle => '删除账本？';

  @override
  String deleteLedgerBody(String name) {
    return '将删除「$name」及其全部账目、账户和分类，且无法恢复。';
  }

  @override
  String get ledgerDeleted => '账本已删除';

  @override
  String get accountCurrenciesHint => '可选。用这些币种记账时直接记入该币种余额，不做换算。';

  @override
  String accountMainChangeNote(String from) {
    return '$from 会保留为其他货币，已有账目的币种保持不变。';
  }

  @override
  String accountCurrencyInUse(String currencies) {
    return '$currencies 在该账户中还有账目，不能移除。';
  }

  @override
  String get balanceInCurrency => '余额币种';

  @override
  String importAddsCurrencies(String account, String currencies) {
    return '$account：新增 $currencies';
  }
}
