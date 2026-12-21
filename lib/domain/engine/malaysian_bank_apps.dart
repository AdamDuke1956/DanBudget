import '../../data/local/app_database.dart' show AccountsTableData;

import 'malaysian_bank_app.dart';

export 'malaysian_bank_app.dart';

abstract final class MalaysianBankApps {
  static const all = MalaysianBankApp.all;

  static MalaysianBankApp? byPackage(String packageName) =>
      MalaysianBankApp.byPackage(packageName);

  static String displayNameFor(String packageName) =>
      byPackage(packageName)?.shortName ?? packageName;

  static String? defaultPackageForPresetName(String presetName) =>
      switch (presetName) {
        'Maybank' || 'MAE by Maybank' => 'com.maybank2u.life',
        'Bank Islam (BIMB)' => 'com.bankislam.bimbmobile',
        "Touch 'n Go eWallet" => 'my.com.tngdigital.ewallet',
        'CIMB Bank' => 'com.cimbmalaysia.octo',
        'GXBank' => 'my.com.gxbank.app',
        'GrabPay' => 'com.grabtaxi.passenger',
        'ShopeePay' => 'com.shopee.my',
        'Boost eWallet' => 'my.com.myboost',
        'Boost Bank' => 'my.com.boostbank.app',
        'BigPay' => 'com.bigpayme.mobile',
        'RHB Bank' => 'com.rhbgroup.rhbmobilebanking',
        'Hong Leong Bank' => 'my.com.hongleong.hlbconnect',
        'Public Bank' => 'com.publicbank.pbengage',
        'Bank Rakyat' => 'my.com.bankrakyat.irakyat',
        'AEON Bank' => 'my.com.aeonbank.mobile',
        'Wise' => 'com.transferwise.android',
        'PayPal' => 'com.paypal.android.p2pmobile',
        _ => null,
      };

  static int? guessAccountId(
    List<AccountsTableData> accounts,
    Map<int, String> explicitLinks,
    String packageName,
  ) {
    for (final account in accounts) {
      if (explicitLinks[account.id] == packageName) return account.id;
    }
    final app = byPackage(packageName);
    if (app != null) {
      for (final keyword in app.nameKeywords) {
        for (final account in accounts) {
          if (!explicitLinks.containsKey(account.id) &&
              account.name.toLowerCase().contains(keyword)) {
            return account.id;
          }
        }
      }
    }
    return accounts.where((a) => a.isDefault).firstOrNull?.id ??
        accounts.where((a) => a.isLiquidOnHand).firstOrNull?.id;
  }
}
