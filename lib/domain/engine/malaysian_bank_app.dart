class MalaysianBankApp {
  final String packageName;
  final String shortName;
  final String accountType;
  final List<String> nameKeywords;

  const MalaysianBankApp(
    this.packageName,
    this.shortName,
    this.accountType,
    this.nameKeywords,
  );

  static const all = [
    MalaysianBankApp('com.maybank2u.life', 'MAE', 'bank', [
      'mae',
      'maybank',
      'm2u',
    ]),
    MalaysianBankApp('com.maybank2u.m2umobile', 'Maybank2u', 'bank', [
      'm2u',
      'maybank',
      'mae',
    ]),
    MalaysianBankApp('com.bankislam.bimbmobile', 'BIMB', 'bank', [
      'bimb',
      'bank islam',
      'islam',
    ]),
    MalaysianBankApp('com.bankislam.go', 'GO by Bank Islam', 'bank', [
      'bimb',
      'bank islam',
      'islam',
    ]),
    MalaysianBankApp('my.com.bankislam.bimbmobile', 'BIMB Mobile', 'bank', [
      'bimb',
      'bank islam',
      'islam',
    ]),
    MalaysianBankApp('my.com.tngdigital.ewallet', 'TNG eWallet', 'ewallet', [
      'touch',
      'tng',
      'ewallet',
    ]),
    MalaysianBankApp('com.cimbmalaysia.octo', 'CIMB OCTO', 'bank', [
      'cimb',
      'octo',
    ]),
    MalaysianBankApp('my.com.cimb.cimbclicks', 'CIMB Clicks', 'bank', [
      'cimb',
      'clicks',
    ]),
    MalaysianBankApp('my.com.gxbank.app', 'GXBank', 'bank', [
      'gxbank',
      'gx bank',
    ]),
    MalaysianBankApp('com.grabtaxi.passenger', 'GrabPay', 'ewallet', ['grab']),
    MalaysianBankApp('com.shopee.my', 'ShopeePay', 'ewallet', ['shopee']),
    MalaysianBankApp('my.com.myboost', 'Boost', 'ewallet', [
      'boost ewallet',
      'boost',
    ]),
    MalaysianBankApp('my.com.boostbank.app', 'Boost Bank', 'bank', [
      'boost bank',
      'boost',
    ]),
    MalaysianBankApp('com.bigpayme.mobile', 'BigPay', 'ewallet', [
      'bigpay',
      'big pay',
    ]),
    MalaysianBankApp('com.rhbgroup.rhbmobilebanking', 'RHB', 'bank', ['rhb']),
    MalaysianBankApp('my.com.hongleong.hlbconnect', 'HLB', 'bank', [
      'hong leong',
      'hlb',
    ]),
    MalaysianBankApp('com.publicbank.pbengage', 'Public Bank', 'bank', [
      'public bank',
      'pbb',
      'pb engage',
    ]),
    MalaysianBankApp('my.com.bankrakyat.irakyat', 'Bank Rakyat', 'bank', [
      'rakyat',
    ]),
    MalaysianBankApp('my.com.aeonbank.mobile', 'AEON Bank', 'bank', ['aeon']),
    MalaysianBankApp('com.transferwise.android', 'Wise', 'bank', [
      'wise',
      'transferwise',
    ]),
    MalaysianBankApp('com.paypal.android.p2pmobile', 'PayPal', 'ewallet', [
      'paypal',
    ]),
  ];

  static MalaysianBankApp? byPackage(String packageName) =>
      all.where((app) => app.packageName == packageName).firstOrNull;
}
